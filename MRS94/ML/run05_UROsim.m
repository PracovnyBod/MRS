clear all; 
close all;
clc;

% Change this to correct filename for saving data
dataRepoFilename = 'UROsim_data';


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

% parametre simulovaneho riadeneho systemu (RS)
syspar = [K_PB, T_PB];





%% ----------------------------------------------------------------------------
% Parametre regulátora

lambda = 0.5

r_0 = 1 / (K_PB * lambda);
r_m1 = 1 / (K_PB * T_PB * lambda);

% parametre simulovaneho riadiaceho systemu
regpar = [r_0, r_m1];






%% ----------------------------------------------------------------------------
% Simulácia URO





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








% -------------------------------------- 
function dot_x = fcnF(t, x, u, syspar)
    par_a = (1/syspar(2));
    par_b = (syspar(1)/syspar(2));
    dot_x = - par_a * x + par_b * u;
end

% -------------------------------------- 
function [u, mem] = control_law(sig_w, sig_y_k, mem, T_s, regpar)

    % u je akcny zasah
    % mem je pamat - hodnoty, ktore sa maju ulozit do pamate
    % (v tomto pripade mem obsahuje integral regulacnej odchylky)

    par_r_0 = regpar(1);
    par_r_m1 = regpar(2);
    
    sig_e = sig_w - sig_y_k;

    sig_e_i = mem;
    sig_e_i = sig_e_i + sig_e * T_s;

    u = par_r_0 * sig_e + par_r_m1 * sig_e_i;

    mem = sig_e_i;
end






% ----------------------------------------------- setup: time constants
T_s = 0.025;
T_stop = Tstop_computed;

% ----------------------------------------------- setup: pre-defined signals
sig_w = 1; 

% ----------------------------------------------- setup: mem init (for control law)
mem = 0; 

% ----------------------------------------------- setup: logger
logger_chunksize = ceil(T_stop/T_s);
logger_numcols = 4; % [t, u, y, w]
logger_data = NaN(logger_chunksize, logger_numcols);
logger_counter = 1;




% ----------------------------------------------- Krok 0
% ---------------------- blok časových premenných
time_elapsed = 0;

% ---------------------- blok riadeného systému
% výstupy RS: stanovenie hodnôt
sig_y_k = 0;
% simulácia RS: inicializácia
sig_y_sim = 0;

% ---------------------- blok akčného zásahu
sig_w_k = sig_table_lookup(time_elapsed, w_table);
[sig_u, mem] = control_law(sig_w_k, sig_y_k, mem, T_s, regpar);

% ---------------------- blok logovania dát
logger_data(logger_counter, :) = [time_elapsed, NaN, sig_y_k, sig_w_k];
logger_counter = logger_counter + 1;





% ----------------------------------------------- Hlavný cyklus
while time_elapsed <= T_stop

    % ---------------------- blok časových premenných
    time_elapsed = time_elapsed + T_s;
    time_simspan = [time_elapsed, time_elapsed + T_s];

    % ---------------------- blok riadeného systému
    % vstupy RS: nadobudnutie hodnôt
    sig_u_k = sig_u;
    % vstupy RS: zápis hodnôt 
    % -- sig_u_k je aktuálny vstup simulovaného riadeného systému.
    % výstupy RS: nadobudnutie hodnôt
    sig_y_k = sig_y_sim;
    %%%%%%%%%%%%%%%
    % simulácia RS: 
    [t, x] = ode45(@(t,x) fcnF(t,x,sig_u_k,syspar), time_simspan, sig_y_k);
    sig_y_sim = x(end);




    % ---------------------- blok akčného zásahu
    sig_w_k = sig_table_lookup(time_elapsed, w_table);
    [sig_u, mem] = control_law(sig_w_k, sig_y_k, mem, T_s, regpar);

    % ---------------------- blok logovania dát
    logger_data(logger_counter,:) = [time_elapsed, sig_u_k, sig_y_k, sig_w_k];
    logger_counter = logger_counter + 1;    

end




% ----------------------------------------------- Vykreslenie logovaných dát


plot_t = logger_data(:, 1);
plot_u = logger_data(:, 2); 
plot_y = logger_data(:, 3);
plot_w = logger_data(:, 4);


figure(1)

title('Simulácia URO');

subplot(2,1,1)
plot(plot_t, plot_w, '.r', 'MarkerSize', 10);
hold on;
plot(plot_t, plot_y, '.b', 'MarkerSize', 10);
hold off;

grid on;
xlabel('čas [s]');
ylabel('Δy [ot./min]');
legend('w [ot./min]', 'Δy [ot./min]', 'Location', 'best');



subplot(2,1,2)
plot(plot_t, plot_u, '.k', 'MarkerSize', 10);

grid on;
xlabel('čas [s]');
ylabel('Δu [V]');
legend('Δu [V]', 'Location', 'best');

fontsize(20, 'points')


%% ----------------------------------------------------------------------------
% Save Data
dataRepoPath = './dataRepo';
if ~exist(dataRepoPath, 'dir')
    mkdir(dataRepoPath);
end

dateString = string(datestr(datetime('now'), "yyyy_mm_dd_HH_MM_ss"));

% Trim pre-allocated matrix down to collected samples
logger_data = logger_data(1:logger_counter-1, :);

colNames = {'t', 'u', 'y', 'w'};
finalDataTable = array2table(logger_data, 'VariableNames', colNames);

writetable(finalDataTable, fullfile(dataRepoPath, dataRepoFilename + "_" + dateString + ".csv"));
writetable(finalDataTable, fullfile(dataRepoPath, dataRepoFilename + "_" + "last.csv"));
