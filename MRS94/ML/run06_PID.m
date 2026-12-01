close all; 
clear all;
clc;



% Change this to the correct COM port
COMPORT = "COM5";
% Change this to correct filename for saving data
dataRepoFilename = 'PID_data';



dataRepoPath = './dataRepo/';

%% ----------------------------------------------------------------------------
% Model prevodovej charakteristiky je polynóm 2. stupňa:
Theta_prevod = readmatrix(fullfile(dataRepoPath, "Theta_prevod.csv"), 'Delimiter', ',')

% Z dokumentácie o meraní PCH
u_PB = 50;
Du = 5;


% Dopočítanie zvyšných informácií (statických vlastností)
Theta_prevod_sklon = polyder(Theta_prevod);

y_PB = polyval(Theta_prevod, u_PB)
K_PB = polyval(Theta_prevod_sklon, u_PB)




% identifikovane z PCH
T_PB = readmatrix(fullfile(dataRepoPath, "ident_T.csv"), 'Delimiter', ',')

%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
y_PB_PCH_korekcia = 0
y_PB = y_PB - y_PB_PCH_korekcia
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

get_to_PB_time = 10; % s






%% ----------------------------------------------------------------------------
% Parametre regulátora

lambda = 0.5

r_0 = 1 / (K_PB * lambda);
r_m1 = 1 / (K_PB * T_PB * lambda);

% parametre simulovaneho riadiaceho systemu
regpar = [r_0, r_m1];






%% ----------------------------------------------------------------------------



% -------------------------------------- pre-defined signals
w_PB = 0;
Dw = 200;
steadyInterval = 5; % s

w_table = [ 0*steadyInterval,   w_PB;
            1*steadyInterval,   w_PB + Dw;
            2*steadyInterval,   w_PB;
            3*steadyInterval,   w_PB - Dw;
            4*steadyInterval,   w_PB;
            5*steadyInterval,   w_PB + Dw;
            6*steadyInterval,   w_PB;
            7*steadyInterval,   w_PB - Dw;
            8*steadyInterval,   w_PB;
            ];
    
Tstop_computed = length(w_table(:,1)) * steadyInterval



function sig = sig_table_lookup(t, sig_table)
    % t - time in seconds
    % sig_table - 2D array with time and corresponding u values
    % sig - output value based on the lookup table

    % Find the index of the last time point that is less than or equal to t
    idx = find(sig_table(:, 1) <= t, 1, 'last');
    
    if isempty(idx)
        sig = sig_table(1, 2); % If t is before the first entry, return the first value
    else
        sig = sig_table(idx, 2); % Return the corresponding value from the second column
    end
end












function [u, mem] = control_law(sig_w, sig_y_k, mem, T_s, regpar)

    % u je akcny zasah
    % mem je pamat - hodnoty, ktore sa maju ulozit do pamate
    % (v tomto pripade mem obsahuje integral regulacnej odchylky)


    par_r_0 = regpar(1);
    par_r_m1 = regpar(2);
    
    if isnan(sig_w) 
        sig_e = 0;
    else
        sig_e = sig_w - sig_y_k;
    end

    sig_e_i = mem;
    sig_e_i = sig_e_i + sig_e * T_s;

    u = par_r_0 * sig_e + par_r_m1 * sig_e_i;

    mem = sig_e_i;
end





% function sig_y_k = compute_feedback(time_elapsed, waitTime, w, y, y_PB)

%     if time_elapsed < waitTime
%         sig_y_k = w;
%     else
%         sig_y_k = y - y_PB;
%     end

% end






% ----------------------------------------------- setup: mem init (for control law)
mem = 0; 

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
sig_vars.sig_OUT5 = NaN;    % w-setpoint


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

    NUM_OF_BYTES_receive = 4 * (length(fieldnames(sig_vars)) - 2); % -2 is for sig_IN1 and sig_OUT5, which are not received from the MCU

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
    
    % ------------------------------------------ control law block
    if time_vars.time_elapsed < get_to_PB_time
        sig_vars.sig_OUT5 = NaN;
    else
        sig_vars.sig_OUT5 = sig_table_lookup(time_vars.time_elapsed, w_table);
    end
    sig_w_k = sig_vars.sig_OUT5;
    sig_y_k = sig_vars.sig_OUT4 - y_PB;
    [sig_u, mem] = control_law(sig_w_k, sig_y_k, mem, Ts, regpar);
    sig_u = sig_u + u_PB; % add the operating point to the control actions

    % ------------------------------------------ logger block
    logger_data(logger_counter, :) = [cellfun(@(f) time_vars.(f), fieldnames(time_vars)); cellfun(@(f) sig_vars.(f), fieldnames(sig_vars))];
    logger_counter = logger_counter + 1;    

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
            if sig_u > 100
                 sig_vars.sig_IN1 = 100;
            elseif sig_u < 10
                 sig_vars.sig_IN1 = 10;
            else
                 sig_vars.sig_IN1 = sig_u;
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




            % ---------------------------------- control law block
            if time_vars.time_elapsed < get_to_PB_time
                sig_vars.sig_OUT5 = NaN;
            else
                sig_vars.sig_OUT5 = sig_table_lookup(time_vars.time_elapsed, w_table);
            end
            sig_w_k = sig_vars.sig_OUT5;
            sig_y_k = sig_vars.sig_OUT4 - y_PB;
            [sig_u, mem] = control_law(sig_w_k, sig_y_k, mem, time_vars.time_delta, regpar);
            sig_u = sig_u + u_PB; % add the operating point to the control actions


            % ---------------------------------- logger block
            logger_data(logger_counter, :) = [cellfun(@(f) time_vars.(f), fieldnames(time_vars)); cellfun(@(f) sig_vars.(f), fieldnames(sig_vars))];
            logger_counter = logger_counter + 1;
            % print to console
            if mod(logger_counter-1, logger_consolePeriod) == 0
                fprintf(logger_consolerowFmt, logger_data(logger_counter-1, :));
            end            
                        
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









figure(333)



subplot(2,1,1)
plot(finalDataTable.time_elapsed, finalDataTable.sig_OUT5 + (y_PB), '.r', 'MarkerSize', 10);
hold on;
plot(finalDataTable.time_elapsed, finalDataTable.sig_OUT4, '.b', 'MarkerSize', 10);
plot([0, get_to_PB_time], [y_PB, y_PB], '--m', 'LineWidth', 2);
hold off;

ylim([y_PB - 300, y_PB + 300]);

grid on;
xlabel('čas [s]');
ylabel('[ot./min]');
legend('w + y_{PB}', 'y', 'y_{PB}', 'Location', 'best');



subplot(2,1,2)
plot(finalDataTable.time_elapsed, finalDataTable.sig_IN1, '.k', 'MarkerSize', 10);

grid on;
xlabel('čas [s]');
ylabel('u [%]');
legend('u [%]', 'Location', 'best');

ylim([u_PB - 20, u_PB + 20]);

fontsize(20, 'points')


