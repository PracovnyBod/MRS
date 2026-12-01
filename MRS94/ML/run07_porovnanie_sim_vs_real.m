close all; 
clear all;
clc;



%% ----------------------------------------------------------------------------    
% Načítanie dát z CSV súboru

dataRepoPath = './dataRepo/';
dataFile = 'UROsim_data_last.csv';
UROsim_data = readtable(fullfile(dataRepoPath, dataFile));




dataRepoPath = './dataRepo/';
dataFile = 'PID_data_last.csv';
PID_data = readtable(fullfile(dataRepoPath, dataFile));





Theta_prevod = readmatrix(fullfile(dataRepoPath, "Theta_prevod.csv"), 'Delimiter', ',')
u_PB = 50;
y_PB = polyval(Theta_prevod, u_PB)



get_to_PB_time = 10; % s


plot_uPB_korekcia = u_PB - PID_data.sig_IN1(end)




%% ----------------------------------------------------------------------------
% Vykreslenie  dát

figure(1);

title("Porovnanie simulácie a reálneho URO");

ax(1) = subplot(2,1,1);

plot(PID_data.time_elapsed, PID_data.sig_OUT4, '.k', 'MarkerSize', 10, 'LineWidth', 2);

hold on;

plot(UROsim_data.t, UROsim_data.y + y_PB, '.r', 'MarkerSize', 10);

ylim([y_PB - 300, y_PB + 300]);
xlim([get_to_PB_time + 2, max(PID_data.time_elapsed)]);

legend('real', 'sim', 'Location', 'best');
grid on;
xlabel('čas [s]');
ylabel('[ot./min]');

ax(2) = subplot(2,1,2);

plot(PID_data.time_elapsed, PID_data.sig_IN1, '.k', 'MarkerSize', 10, 'LineWidth', 2);

hold on;

plot(UROsim_data.t, UROsim_data.u + u_PB - plot_uPB_korekcia, '.r', 'MarkerSize', 10);

ylim([u_PB - 20, u_PB + 20]);
xlim([get_to_PB_time + 2, max(PID_data.time_elapsed)]);

grid on;
xlabel('čas [s]');
ylabel('[%]');


fontsize(20, 'points')

linkaxes(ax, 'x');