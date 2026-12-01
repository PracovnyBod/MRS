close all; 
clear all;
clc;



%% ----------------------------------------------------------------------------    
% Načítanie dát z CSV súboru

dataRepoPath = './dataRepo/';
dataFile = 'PCH_data_last.csv';
dataTable = readtable(fullfile(dataRepoPath, dataFile));




% Pomenovanie signálov pre lepšiu orientáciu

sig_t = dataTable.time_elapsed;
sig_u = dataTable.sig_IN1;
sig_y = dataTable.sig_OUT4;



%% ----------------------------------------------------------------------------
% Vykreslenie surových dát

figure(1);

subplot(2,1,1);
plot(sig_t, sig_u, '.k', 'MarkerSize', 10);

grid on;
xlabel('čas [s]');
ylabel('[%]');
legend('u [%]');

subplot(2,1,2);
plot(sig_t, sig_y, 'ok', 'MarkerSize', 5);

grid on;
xlabel('čas [s]');
ylabel('[ot./min]');
legend('y [ot./min]');

fontsize(20, 'points')



%% ----------------------------------------------------------------------------
% Vykreslenie vystrihnutých dát

% Z dokumentácie o meraní PCH
u_PB = 50;
Du = 5;
steadyInterval = 20; % s

% Voľba ďalších parametrov pre vystrihnutie dát
time_preStep = 1; % s
time_postStep = 15; % s

% detekcia presného času skoku:
edge_u_idx = find(diff(sig_u), 1, 'last') + 1;
time_step = sig_t(edge_u_idx )



mask_PCH = (sig_t >= (time_step - time_preStep)) & (sig_t <= (time_step + time_postStep)); 

sig_t_cut = sig_t(mask_PCH);
sig_u_cut = sig_u(mask_PCH);
sig_y_cut = sig_y(mask_PCH);



figure(2);
subplot(2,1,1);
plot(sig_t_cut, sig_u_cut, '.k', 'MarkerSize', 10);
grid on;
xlabel('čas [s]');
ylabel('u [%]');



subplot(2,1,2);
plot(sig_t_cut, sig_y_cut, 'ok', 'MarkerSize', 5, 'LineWidth', 2);
grid on;
xlabel('čas [s]');
ylabel('y [ot./min]');


fontsize(20, 'points')




%% ----------------------------------------------------------------------------
% Informácie z merania prevodovej charakteristiky a stanovenia jej modelu
% Model prevodovej charakteristiky je polynóm 2. stupňa:
% nacitanie Theta_prevod z CSV suboru
Theta_prevod = readmatrix(fullfile(dataRepoPath, "Theta_prevod.csv"), 'Delimiter', ',')


% Dopočítanie zvyšných informácií (statických vlastností)
Theta_prevod_sklon = polyder(Theta_prevod);

y_PB = polyval(Theta_prevod, u_PB)
K_PB = polyval(Theta_prevod_sklon, u_PB)






%% ----------------------------------------------------------------------------
% Zobrazenie pracovného bodu a informácií na základe modelu prevodovej charakteristiky


tmp_linePlot_x = linspace(sig_t_cut(1), sig_t_cut(end), 100);

tmp_linePlot_u_PB = u_PB * ones(size(tmp_linePlot_x));
tmp_linePlot_y_PB = y_PB * ones(size(tmp_linePlot_x));

tmp_linePlot_ss_delta_y = (K_PB*(Du) + y_PB) * ones(size(tmp_linePlot_x));


preStepMask = (sig_t_cut < time_step);
preStep_t = sig_t_cut(preStepMask);
preStep_y = sig_y_cut(preStepMask);




figure(3);
subplot(2,1,1);
plot(sig_t_cut, sig_u_cut, '.k', 'MarkerSize', 10);
hold on;
plot(tmp_linePlot_x, tmp_linePlot_u_PB, 'r--', 'LineWidth', 4);
grid on;
xlabel('čas [s]');
ylabel('u [%]');
legend('u [%]', 'u_{PB} [%]', 'Location', 'best');
title('Zobrazenie pracovného bodu a informácií na základe modelu prevodovej charakteristiky');

subplot(2,1,2);
plot(sig_t_cut, sig_y_cut, 'ok', 'MarkerSize', 5, 'LineWidth', 2);
hold on;
plot(tmp_linePlot_x, tmp_linePlot_y_PB, 'r--', 'LineWidth', 4);
plot(tmp_linePlot_x, tmp_linePlot_ss_delta_y, 'b--', 'LineWidth', 4);
plot(preStep_t, preStep_y, 'or', 'MarkerSize', 5, 'LineWidth', 4);
grid on;
xlabel('čas [s]');
ylabel('y [ot./min]');
legend('y [ot./min]', 'y_{PB} [ot./min]', 'ss Δ y + y_{PB} [ot./min]', 'Location', 'best');

fontsize(20, 'points')





%% ----------------------------------------------------------------------------
% Korekcia y_PB pre konkrétnu PCH

y_PB_PCH_korekcia = y_PB - mean(preStep_y)


tmp_linePlot_y_PB = y_PB - y_PB_PCH_korekcia * ones(size(tmp_linePlot_x));
tmp_linePlot_ss_delta_y = (K_PB*(Du) + (y_PB - y_PB_PCH_korekcia)) * ones(size(tmp_linePlot_x));


figure(4);
subplot(2,1,1);
plot(sig_t_cut, sig_u_cut, '.k', 'MarkerSize', 10);
hold on;
plot(tmp_linePlot_x, tmp_linePlot_u_PB, 'r--', 'LineWidth', 4);
grid on;
xlabel('čas [s]');
ylabel('u [%]');
legend('u [%]', 'u_{PB} [%]', 'Location', 'best');


subplot(2,1,2);
plot(sig_t_cut, sig_y_cut, 'ok', 'MarkerSize', 5, 'LineWidth', 2);
hold on;
plot(tmp_linePlot_x, tmp_linePlot_y_PB, 'r--', 'LineWidth', 4);
plot(tmp_linePlot_x, tmp_linePlot_ss_delta_y, 'b--', 'LineWidth', 4);
plot(preStep_t, preStep_y, 'or', 'MarkerSize', 5, 'LineWidth', 4);
grid on;
xlabel('čas [s]');
ylabel('y [ot./min]');
legend('y [ot./min]', 'y_{PB} - korekcia', 'ss Δ y + (y_{PB} - korekcia)', 'Location', 'best');
title('Korekcia y_{PB} pre konkrétnu PCH');
fontsize(20, 'points')




%% ----------------------------------------------------------------------------
% Posunutie dát v x a y osi


sig_t_shift = sig_t_cut - time_step;
sig_y_shift = sig_y_cut - (y_PB - y_PB_PCH_korekcia);
sig_u_shift = sig_u_cut - u_PB;




figure(5);
subplot(2,1,1);
plot(sig_t_shift, sig_u_shift, '.k', 'MarkerSize', 10);
grid on;
xlabel('čas [s]');
ylabel('Δ u [%]');
title('Posunutie dát v x a y osi');

subplot(2,1,2);
plot(sig_t_shift, sig_y_shift, 'ok', 'MarkerSize', 5, 'LineWidth', 2);
grid on;
xlabel('čas [s]');
ylabel('Δ y [ot./min]');

fontsize(20, 'points')





%% ----------------------------------------------------------------------------
% Identifikácia časovej konštanty T

ss_delt_y = K_PB * Du;
ss_delt_y_63 = 0.63 * ss_delt_y;
ss_delt_y_63_band = [0.63 - 0.02, 0.63 + 0.02] * ss_delt_y;

tmp_linePlot_x = linspace(sig_t_shift(1), sig_t_shift(end), 100);
tmp_linePlot_100 = ss_delt_y * ones(size(tmp_linePlot_x));
tmp_linePlot_63 = ss_delt_y_63 * ones(size(tmp_linePlot_x));



ss_delt_y_63_mask = (sig_y_shift >= ss_delt_y_63_band(1)) & (sig_y_shift <= ss_delt_y_63_band(2));

T = mean(sig_t_shift(ss_delt_y_63_mask))
writematrix(T, fullfile(dataRepoPath, "ident_T.csv"), 'Delimiter', ',');

analytic_t = linspace(0, sig_t_shift(end), 100);
analytic_y_t = K_PB * Du * (1 - exp((-1/T)*analytic_t));



figure(6);

plot(sig_t_shift, sig_y_shift, 'ok', 'MarkerSize', 5, 'LineWidth', 2);
hold on;
plot(tmp_linePlot_x, tmp_linePlot_100, 'r--', 'LineWidth', 2);
plot(tmp_linePlot_x, tmp_linePlot_63, 'm--', 'LineWidth', 2);
plot(sig_t_shift(ss_delt_y_63_mask), sig_y_shift(ss_delt_y_63_mask), 'om', 'MarkerSize', 5, 'LineWidth', 2);
plot(analytic_t, analytic_y_t, 'r-', 'LineWidth', 3);

legend('Δ y(t) data', 'Δ y(∞)', '63% Δ y(∞)', 'data in band', 'Δ y(t) model', 'Location', 'best');

grid on;
xlabel('čas [s]');
ylabel('Δ y [ot./min]');
title('Identifikácia časovej konštanty T');

fontsize(20, 'points')





