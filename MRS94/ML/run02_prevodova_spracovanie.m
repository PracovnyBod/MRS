close all; 
clear all;
clc;



%% ----------------------------------------------------------------------------    
% Načítanie dát z CSV súboru

dataRepoPath = './dataRepo/';
dataFile = 'SCH_data_last.csv';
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
figure(2);
subplot(2,1,1);
plot(sig_t, sig_u, '.k', 'MarkerSize', 10);
grid on;
xlabel('čas [s]');
ylabel('u [%]');



subplot(2,1,2);
plot(sig_t, sig_y, 'ok', 'MarkerSize', 5);
grid on;
xlabel('čas [s]');
ylabel('y [ot./min]');


fontsize(20, 'points')



%% ---------------------------------------
% Detekcia nábežných hrán signálu u

% Vytvorenie vektoru s nábežnými hranami
edge_u = find(diff(sig_u) > 0);

% Vytvorenie vektoru s časmi nábežných hrán
edge_t = sig_t(edge_u);

% Priemerný čas medzi nábežnými hranami
edge_delta_t = mean(diff(edge_t));

% podiel ustáleného stavu
ss_podiel = 0.1;



%% ---------------------------------------
% vyznačenie ustálených stavov na grafe

for i = 1:length(edge_t)

    ss_interval = [edge_t(i) + edge_delta_t * (1-ss_podiel), edge_t(i) + edge_delta_t];

    i_mask = (sig_t >= ss_interval(1)) & (sig_t <= ss_interval(2));

    subplot(2,1,1);
    hold on;
    plot(sig_t(i_mask), sig_u(i_mask), '.r', 'MarkerSize', 20);
    subplot(2,1,2);
    hold on;
    plot(sig_t(i_mask), sig_y(i_mask), 'or', 'MarkerSize', 10);
    
end

%% ---------------------------------------
% Výpočet priemerov v ustálených stavoch a vytvorenie prevodovej charakteristiky

prevodova_charakteristika = [];

for i = 1:length(edge_t)

    ss_interval = [edge_t(i) + edge_delta_t * (1-ss_podiel), edge_t(i) + edge_delta_t];

    i_mask = (sig_t >= ss_interval(1)) & (sig_t <= ss_interval(2));

    ss_u = mean(sig_u(i_mask));
    ss_y = mean(sig_y(i_mask));

    prevodova_charakteristika(i, :) = [ss_u, ss_y];
    
end

format shortG
prevodova_charakteristika


%% ---------------------------------------
% Vykreslenie prevodovej charakteristiky

figure(3);

plot(prevodova_charakteristika(:,1), prevodova_charakteristika(:,2), 'ok', 'MarkerSize', 10, 'LineWidth', 3);

grid on;
xlabel('u [%]');
ylabel('y [ot./min]');
title('Prevodová charakteristika');
fontsize(20, 'points')







%% ----------------------------------------------------------------------------
% Model prevodovej charakteristiky

% Nech je to polynóm 2. stupňa

Theta_prevod = polyfit(prevodova_charakteristika(:,1), prevodova_charakteristika(:,2), 2)

% ulozit Theta_prevod do csv suboru
writematrix(Theta_prevod, fullfile(dataRepoPath, "Theta_prevod.csv"), 'Delimiter', ',');





modelPlot_x = linspace(min(prevodova_charakteristika(:,1)), max(prevodova_charakteristika(:,1)), 100);
modelPlot_y = polyval(Theta_prevod, modelPlot_x);

figure(4);

plot(prevodova_charakteristika(:,1), prevodova_charakteristika(:,2), 'ok', 'MarkerSize', 10, 'LineWidth', 3);
hold on;
plot(modelPlot_x, modelPlot_y, '-r', 'LineWidth', 2);

legend('prevodová charakteristika', 'model prevodovej charakteristiky', 'Location', 'best');

grid on;
xlabel('u [%]');
ylabel('y [ot./min]');
title('Prevodová charakteristika');
fontsize(20, 'points')



%% ----------------------------------------------------------------------------
% Sklon prevodovej charakteristiky na základe modelu

Theta_prevod_sklon = polyder(Theta_prevod);
modelPlot_y_sklon = polyval(Theta_prevod_sklon, modelPlot_x);

figure(5);
subplot(2,1,1);
plot(prevodova_charakteristika(:,1), prevodova_charakteristika(:,2), 'ok', 'MarkerSize', 10, 'LineWidth', 3);
hold on;
plot(modelPlot_x, modelPlot_y, '-r', 'LineWidth', 2);
legend('prevodová charakteristika', 'model prevodovej charakteristiky', 'Location', 'best');
grid on;
xlabel('u [%]');
ylabel('y [ot./min]');
title('Prevodová charakteristika');
subplot(2,1,2);
plot(modelPlot_x, modelPlot_y_sklon, '-r', 'LineWidth', 2);
legend('sklon (derivácia) prevodovej charakteristika', 'Location', 'best');
grid on;
xlabel('u [%]');
ylabel('dy [ot./min^2]');
title('Sklon prevodovej charakteristiky');
fontsize(20, 'points')





%% ----------------------------------------------------------------------------
% Voľba pracovného bodu

u_PB = 50; % [%]

% Výpočet y_PB na základe modelu prevodovej charakteristiky
y_PB = polyval(Theta_prevod, u_PB)
% Výpočet statického zosilnenia na základe modelu prevodovej charakteristiky
K_PB = polyval(Theta_prevod_sklon, u_PB)




figure(6);
subplot(2,1,1);
plot(prevodova_charakteristika(:,1), prevodova_charakteristika(:,2), 'ok', 'MarkerSize', 10, 'LineWidth', 3);
hold on;
plot(modelPlot_x, modelPlot_y, '-r', 'LineWidth', 2);

grid on;
xlabel('u [%]');
ylabel('y [ot./min]');
title('Prevodová charakteristika');
subplot(2,1,2);
plot(modelPlot_x, modelPlot_y_sklon, '-r', 'LineWidth', 2);

grid on;
xlabel('u [%]');
ylabel('dy [ot./min^2]');
title('Sklon prevodovej charakteristiky');
fontsize(20, 'points')



subplot(2,1,1);
hold on;
plot(u_PB, y_PB, '+b', 'MarkerSize', 100, 'LineWidth', 1.5);
legend('prevodová charakteristika', 'model prevodovej charakteristiky', 'pracovný bod', 'Location', 'best');

subplot(2,1,2);
hold on;
plot(u_PB, K_PB, '_b', 'MarkerSize', 60, 'LineWidth', 3);
legend('sklon (derivácia) prevodovej charakteristika', 'statické zosilnenie v PB (ss model)', 'Location', 'best');




%% ----------------------------------------------------------------------------
% Dotyčnica modelu prevodovej charakteristiky v pracovnom bode

dotycnica_K = K_PB;
dotycnica_q = y_PB - dotycnica_K * u_PB;

dotycnica_plot_interval = [u_PB - 12, u_PB + 12];
dotycnica_plot_x = linspace(dotycnica_plot_interval(1), dotycnica_plot_interval(2), 100);
dotycnica_plot_y = dotycnica_K * dotycnica_plot_x + dotycnica_q;

tmp_mask_prevod = (prevodova_charakteristika(:,1) >= dotycnica_plot_interval(1)) & (prevodova_charakteristika(:,1) <= dotycnica_plot_interval(2));
tmp_mask_prevod_model = (modelPlot_x >= dotycnica_plot_interval(1)) & (modelPlot_x <= dotycnica_plot_interval(2));


figure(7);

plot(prevodova_charakteristika(tmp_mask_prevod,1), prevodova_charakteristika(tmp_mask_prevod,2), 'ok', 'MarkerSize', 10, 'LineWidth', 3);
hold on;
plot(modelPlot_x(tmp_mask_prevod_model), modelPlot_y(tmp_mask_prevod_model), '-r', 'LineWidth', 4);

plot(dotycnica_plot_x, dotycnica_plot_y, '-b', 'LineWidth', 2);
plot(u_PB, y_PB, '+b', 'MarkerSize', 100, 'LineWidth', 1.5);

grid on;
xlabel('u [%]');
ylabel('y [ot./min]');
title('Prevodová charakteristika v okolí pracovného bodu');
legend('prevodová charakteristika', 'model prevodovej charakteristiky', 'dotyčnica v PB', 'pracovný bod', 'Location', 'best');


fontsize(20, 'points')

