close all; 
clear all;
clc;



% Change this to the correct COM port
COMPORT = "COM5";
% Change this to correct filename for saving data
dataRepoFilename = 'SCH_data';


% -------------------------------------- pre-defined signals
ut_range = [10, 100];
noOfPoints = 9;
steadyInterval = 10; % s

ut_times = linspace(0, noOfPoints*steadyInterval, noOfPoints+1)'; % time vector for u_table
ut_values = linspace(ut_range(1), ut_range(2), noOfPoints+1)'; % corresponding u values for u_table
u_table = [ut_times, ut_values]; % combine into a 2D array for lookup
Tstop_computed = length(u_table(:,1)) * steadyInterval

function u = u_table_lookup(t, u_table)
    % t - time in seconds
    % u_table - 2D array with time and corresponding u values
    % u - output value based on the lookup table

    % Find the index of the last time point that is less than or equal to t
    idx = find(u_table(:, 1) <= t, 1, 'last');
    
    if isempty(idx)
        u = u_table(1, 2); % If t is before the first entry, return the first value
    else
        u = u_table(idx, 2); % Return the corresponding value from the second column
    end
end


% -------------------------------------- time setup and plant signals
Tstop = Tstop_computed;
Ts = 0.025;

time_vars = struct();
time_vars.time_elapsed = NaN;
time_vars.time_delta = NaN;

sig_vars = struct();
sig_vars.sig_IN1 = NaN;     % input (PWM)
sig_vars.sig_OUT1 = NaN;    % timestamp from MCU (micros)
sig_vars.sig_OUT2 = NaN;    % received input (PWM)
sig_vars.sig_OUT3 = NaN;    % output (A0)
sig_vars.sig_OUT4 = NaN;    % output (RPM)


% -------------------------------------- logger setup
logger_chunksize = ceil(Tstop/Ts);
logger_numcols = length(fieldnames(time_vars)) + length(fieldnames(sig_vars));
logger_data = NaN(logger_chunksize, logger_numcols);
logger_counter = 1;
logger_consolePeriod = floor(0.5/Ts); % print to console every Nth sample
logger_consolerowFmt    = [repmat(' %12.4f', 1, logger_numcols), '\n'];
logger_consoleheaderFmt    = [repmat(' %12s', 1, logger_numcols), '\n'];


try
    % -------------------------------------- initconnection
    CF_BAUDRATE = 250000;
    CF_TIMEOUT = 5; % s

    NUM_OF_BYTES_receive = 4 * (length(fieldnames(sig_vars)) - 1);

    scon = serialport(COMPORT, CF_BAUDRATE, "Timeout", CF_TIMEOUT);

    % -------------------------------------- Handshake Protocol
    fprintf('Connecting to Arduino on %s...\n', COMPORT);
    flush(scon);
    
    handshake_acked = false;
    while ~handshake_acked
        write(scon, uint8(170), "uint8"); % Send 0xAA (170) sync byte
        pause(Ts);
        
        if scon.NumBytesAvailable >= NUM_OF_BYTES_receive
            bytes = read(scon, NUM_OF_BYTES_receive, "uint8");
            handshake_acked = true;
        end
    end

    fprintf('--- HANDSHAKE SUCCESSFUL ---\n');
    header_names = [fieldnames(time_vars); fieldnames(sig_vars)];
    fprintf(logger_consoleheaderFmt, header_names{:});
    % --------------------------------------------------





    % STEP 0 %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    % ------------------------------------------ time variables block
    time_now = datetime("now");
    time_vars.time_elapsed = 0;
    time_start = time_now;
    time_last = time_now;
    
    % ------------------------------------------ plant block
    % plant inputs: established values
    sig_vars.sig_IN1 = 0.0;
    % plant outputs: established values
    sig_vars.sig_OUT1 = 0.0;     
    sig_vars.sig_OUT2 = 0.0;     
    sig_vars.sig_OUT3 = 0.0;  
    sig_vars.sig_OUT4 = 0.0;  

    % ------------------------------------------ logger block
    logger_data(logger_counter, :) = [cellfun(@(f) time_vars.(f), fieldnames(time_vars)); cellfun(@(f) sig_vars.(f), fieldnames(sig_vars))];
    logger_counter = logger_counter + 1;
    
    % ------------------------------------------ control law block
    u = u_table_lookup(time_vars.time_elapsed, u_table);

    % end of STEP 0 %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
    

    while time_vars.time_elapsed <= Tstop

        % clock
        time_now = datetime("now");

        if seconds(time_now - time_last)  >= Ts % STEP %%%%%%%%%%%%%%

            % ---------------------------------- time variables block
            time_vars.time_elapsed = seconds(time_now - time_start);
            time_vars.time_delta = seconds(time_now - time_last);
            time_last = time_now;

            % ---------------------------------- plant block
            % plant inputs: prepare
            if u > 100
                 sig_vars.sig_IN1 = 100;
            elseif u < 10
                 sig_vars.sig_IN1 = 10;
            else
                 sig_vars.sig_IN1 = u;
            end
            % plant inputs: write (send)
            write(scon, sig_vars.sig_IN1, "single");
            % plant outputs: read (receive)
            bytes = read(scon, NUM_OF_BYTES_receive, "uint8");
            % plant outputs: decode
            sig_vars.sig_OUT1 = double(typecast(uint8(bytes(1:4)), "single"));
            sig_vars.sig_OUT2 = double(typecast(uint8(bytes(5:8)), "single"));
            sig_vars.sig_OUT3 = double(typecast(uint8(bytes(9:12)), "single"));
            sig_vars.sig_OUT4 = double(typecast(uint8(bytes(13:16)), "single"));

            % ---------------------------------- logger block
            logger_data(logger_counter, :) = [cellfun(@(f) time_vars.(f), fieldnames(time_vars)); cellfun(@(f) sig_vars.(f), fieldnames(sig_vars))];
            logger_counter = logger_counter + 1;
            % print to console
            if mod(logger_counter-1, logger_consolePeriod) == 0
                fprintf(logger_consolerowFmt, logger_data(logger_counter-1, :));
            end

            % ---------------------------------- control law block
            u = u_table_lookup(time_vars.time_elapsed, u_table);
                        
        end %%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

    end

catch er
    % Safe shutdown on error
    if exist('scon', 'var')
        write(scon, single(0), "single");
        delete(scon);
    end
    rethrow(er);
end

% -------------------------------------------------- Close Connection
write(scon, single(0), "single");
delete(scon);

% -------------------------------------------------- Save and Plot Data
dataRepoPath = './dataRepo';
if ~exist(dataRepoPath, 'dir')
    mkdir(dataRepoPath);
end

dateString = string(datestr(datetime('now'), "yyyy_mm_dd_HH_MM_ss"));


% Trim pre-allocated matrix down to collected samples
logger_data = logger_data(1:logger_counter-1, :);

colNames = [fieldnames(time_vars); fieldnames(sig_vars)];
finalDataTable = array2table(logger_data, 'VariableNames', colNames);

writetable(finalDataTable, fullfile(dataRepoPath, dataRepoFilename + "_" + dateString + ".csv"));
writetable(finalDataTable, fullfile(dataRepoPath, dataRepoFilename + "_" + "last.csv"));












figure(333);
clf;


subplot(3,1,1)
hold on;
plot(finalDataTable.time_elapsed, finalDataTable.sig_IN1, 'ok');
plot(finalDataTable.time_elapsed, finalDataTable.sig_OUT2, '.r');

title('u [%]');
grid on;
xlabel('čas [s]');



subplot(3,1,2)
hold on;

plot(finalDataTable.time_elapsed, finalDataTable.sig_OUT3, '.r');

title('potenciometer [ADC]');
grid on;
xlabel('čas [s]');

subplot(3,1,3)
hold on;
plot(finalDataTable.time_elapsed, finalDataTable.sig_OUT4, '.r');

title('y [ot./min]');
grid on;
xlabel('čas [s]');

fontsize(20, 'points')


