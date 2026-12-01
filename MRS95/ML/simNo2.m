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
t_odespan = [0:0.5:5];



[t, x] = ode45(@fcnF, t_odespan, x_init);



figure(1)
plot(t, x, '.');
xlabel('čas');
ylabel('stav x(t)');

set(gcf, 'Units', 'centimeters', 'Position', [5, 5, 13, 3.5])
exportgraphics(gcf, 'fig/simNo2fig1.png', 'Resolution', 200)