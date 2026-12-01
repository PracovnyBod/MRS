clear all; 
close all;
clc;



function dot_x = fcnF(t, x, u)
    par_a = (1/10);
    par_b = (1/10);
    dot_x = - par_a * x + par_b * u;
end

function [u, mem] = control_law(sig_w, sig_y_k, mem, T_s)

    % u je akcny zasah
    % mem je pamat - hodnoty, ktore sa maju ulozit do pamate
    % (v tomto pripade mem obsahuje integral regulacnej odchylky)

    par_r_0 = 15;
    par_r_1 = 1;
    
    sig_e = sig_w - sig_y_k;

    sig_e_i = mem;
    sig_e_i = sig_e_i + sig_e * T_s;

    u = par_r_0 * sig_e + par_r_1 * sig_e_i;

    mem = sig_e_i;
end



% ----------------------------------------------- setup: time constants
T_s = 0.025;
T_stop = 5.0;

% ----------------------------------------------- setup: pre-defined signals
sig_w = 1; 

% ----------------------------------------------- setup: mem init (for control law)
mem = 0; 

% ----------------------------------------------- setup: logger
logger_chunksize = ceil(T_stop/T_s);
logger_numcols = 3; % [t, u, y]
logger_data = NaN(logger_chunksize, logger_numcols);
logger_counter = 1;
figure(4)
hold on;



% ----------------------------------------------- Krok 0
% ---------------------- blok časových premenných
time_elapsed = 0;

% ---------------------- blok riadeného systému
% výstupy RS: stanovenie hodnôt
sig_y_k = 0;
% simulácia RS: inicializácia
sig_y_sim = 0;

% ---------------------- blok logovania dát
logger_data(logger_counter, :) = [time_elapsed, NaN, sig_y_k];
logger_counter = logger_counter + 1;
plot(time_elapsed, sig_y_k, '.b', 'MarkerSize', 6);

% ---------------------- blok akčného zásahu
[sig_u, mem] = control_law(sig_w, sig_y_k, mem, T_s);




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
    [t, x] = ode45(@(t,x) fcnF(t,x,sig_u_k), time_simspan, sig_y_k);
    sig_y_sim = x(end);

    % ---------------------- blok logovania dát
    logger_data(logger_counter,:) = [time_elapsed, sig_u_k, sig_y_k];
    logger_counter = logger_counter + 1;
    plot(t, x, '.m', 'MarkerSize', 1);
    plot(time_elapsed, sig_u_k, '.k', 'MarkerSize', 6);
    plot(time_elapsed, sig_y_k, '.b', 'MarkerSize', 6);
    legend('y(k)', 'y(t) (sim)', 'u(k)');


    % ---------------------- blok akčného zásahu
    [sig_u, mem] = control_law(sig_w, sig_y_k, mem, T_s);

end




% ----------------------------------------------- Vykreslenie logovaných dát

figure(4)
hold off;
xlabel('čas');
set(gcf, 'Units', 'centimeters', 'Position', [5, 5, 16, 8])
exportgraphics(gcf, 'fig/simNo5fig4.png', 'Resolution', 240)




plot_t = logger_data(:, 1);
plot_u = logger_data(:, 2); 
plot_y = logger_data(:, 3);


figure(1)
subplot(3,1,1)
plot(plot_t, sig_w * ones(size(plot_t)), '.r', 'MarkerSize', 10);
subplot(3,1,2)
plot(plot_t, plot_y, '.b', 'MarkerSize', 10);
subplot(3,1,3)
plot(plot_t, plot_u, 'ok', 'MarkerSize', 10);


figure(2)
plot(plot_t, sig_w * ones(size(plot_t)), '.r', 'MarkerSize', 10);
hold on;
plot(plot_t, plot_y, '.b', 'MarkerSize', 10);
plot(plot_t, plot_u, '.k', 'MarkerSize', 10);
xlabel('čas');
legend('w(t)', 'y(t)', 'u(t)');

set(gcf, 'Units', 'centimeters', 'Position', [5, 5, 13, 3.5])
exportgraphics(gcf, 'fig/simNo5fig2.png', 'Resolution', 200)


figure(3)
plot([0:1:length(plot_t)-1], sig_w * ones(size(plot_t)), '.r', 'MarkerSize', 10);
hold on;
plot([0:1:length(plot_t)-1], plot_y, '.b', 'MarkerSize', 10);
plot([0:1:length(plot_t)-1], plot_u, '.k', 'MarkerSize', 10);
xlabel('krok');
xticks(0:1:length(plot_t)-1);
legend('w(t)', 'y(t)', 'u(t)');

set(gcf, 'Units', 'centimeters', 'Position', [5, 5, 13, 3.5])
exportgraphics(gcf, 'fig/simNo5fig3.png', 'Resolution', 200)