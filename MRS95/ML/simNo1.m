clear all; close all;
clc;


function dotx = fcnF(t, x)

    % Riadiaci systém 
    w = 1;              
    r_0 = 1;            
                        
    e = w - x;          
    u = r_0 * e;        

    % Riadený systém 
    a = 1;                  
    b = 1;                  
                            
    dotx = -a * x + b * u;  
end



x_init = 0;
t_odespan = [0, 5];



[t, x] = ode45(@fcnF, t_odespan, x_init);



figure(1)
plot(t, x, '.');
xlabel('čas');
ylabel('stav x(t)');

set(gcf, 'Units', 'centimeters', 'Position', [5, 5, 13, 3.5])
exportgraphics(gcf, 'fig/simNo1fig1.png', 'Resolution', 200)



w = 1;
r_0 = 1;

y = x;
e = w - y;
u = r_0 * e;

figure(2)
plot(t, e, '.k');
xlabel('čas');
ylabel('e(t)');

set(gcf, 'Units', 'centimeters', 'Position', [5, 5, 13, 3.5])
exportgraphics(gcf, 'fig/simNo1fig2.png', 'Resolution', 200)

figure(3)
plot(t, u, '.k');
xlabel('čas');
ylabel('u(t)');

set(gcf, 'Units', 'centimeters', 'Position', [5, 5, 13, 3.5])
exportgraphics(gcf, 'fig/simNo1fig3.png', 'Resolution', 200)

figure(4)
plot(t, y, '.');
hold on;
plot(t, w, '.r');
hold off;
xlabel('čas');
% ylabel('u(t)');
legend('y(t)', 'w(t)');

set(gcf, 'Units', 'centimeters', 'Position', [5, 5, 13, 3.5])
exportgraphics(gcf, 'fig/simNo1fig4.png', 'Resolution', 200)