%% 积分器闭环系统：快速收敛 + 低频抗扰 + 高频衰减 + 无振荡
clear; clc; close all;

%% ==================== 1. 时间与频率参数 ====================
t = 0:0.0002:3;                % 缩短仿真时长，提高分辨率
f_noise = 16;                  % 测量噪声频率 (Hz)
w_noise = 2*pi*f_noise;        % rad/s

%% ==================== 2. 二阶系统：PI（极点 -10,-10） ====================
kp2 = 20;  ki2 = 100;
Ac2 = [-kp2, -ki2;
        1,    0];
Ec2 = [1; 0];
Cc2 = [1, 0];
Bn2 = [-kp2; 0];
sys_d2  = ss(Ac2, Ec2, Cc2, 0);
sys_n2  = ss(Ac2, Bn2, Cc2, 0);
sys_nu2 = ss(Ac2, Bn2, [-kp2, -ki2], -kp2);  % 闭环 n->u，含 D=-kp

%% ==================== 3. 三阶系统：PI+LPF（极点 -10,-15,-20） ====================
p_des = [-10, -15, -20];
a2 = -(p_des(1)+p_des(2)+p_des(3));
a1 = p_des(1)*p_des(2)+p_des(2)*p_des(3)+p_des(3)*p_des(1);
a0 = -p_des(1)*p_des(2)*p_des(3);
tau = 1/a2;  kp3 = a1*tau;  ki3 = a0*tau;
fprintf('三阶参数: tau=%.5f s, kp=%.4f, ki=%.4f\n', tau, kp3, ki3);

Ac3 = [0,          0,          1;
       1,          0,          0;
      -kp3/tau,  -ki3/tau,    -1/tau];
Ec3 = [1; 0; 0];
Bn3 = [0; 0; -kp3/tau];
Cc3 = [1, 0, 0];
Cu3 = [0, 0, 1];
sys_d3  = ss(Ac3, Ec3, Cc3, 0);
sys_n3  = ss(Ac3, Bn3, Cc3, 0);
sys_nu3 = ss(Ac3, Bn3, Cu3, 0);

disp('二阶极点:'); disp(eig(Ac2));
disp('三阶极点:'); disp(eig(Ac3));

%% ==================== 4. 频域分析 (Hz) ====================
opts = bodeoptions;
opts.FreqUnits = 'Hz';
opts.Grid = 'on';
opts.XLim = [1e-1, 1e3];

figure('Name','Bode(Hz): n -> u');
bode(sys_nu2, 'b', sys_nu3, 'r--', opts);
legend('二阶 PI (高频趋于 kp)','三阶 PI+LPF (高频衰减)');
title('测量噪声 n \rightarrow 控制量 u');
grid on;

f_h = [100, 1000]; w_h = 2*pi*f_h;
[mag2,~] = bode(sys_nu2, w_h); mag2 = squeeze(mag2);
[mag3,~] = bode(sys_nu3, w_h); mag3 = squeeze(mag3);
slope2 = 20*log10(mag2(2)/mag2(1))/log10(f_h(2)/f_h(1));
slope3 = 20*log10(mag3(2)/mag3(1))/log10(f_h(2)/f_h(1));
fprintf('\n[n->u] 高频段斜率 (100~1000 Hz):\n');
fprintf('  二阶: %.1f dB/dec\n', slope2);
fprintf('  三阶: %.1f dB/dec\n', slope3);

figure('Name','Bode(Hz): n -> x_p');
bode(sys_n2, 'b', sys_n3, 'r--', opts);
legend('二阶','三阶'); title('测量噪声 n \rightarrow 输出 x_p'); grid on;

figure('Name','Bode(Hz): d -> x_p');
bode(sys_d2, 'b', sys_d3, 'r--', opts);
legend('二阶','三阶'); title('输入扰动 d \rightarrow 输出 x_p'); grid on;

%% ==================== 5. 时域：16Hz 噪声注入 ====================
n_in = sin(w_noise*t);
[y_nx2, t_nx2, ~] = lsim(sys_n2, n_in, t, [0;0]);
[y_nx3, t_nx3, ~] = lsim(sys_n3, n_in, t, [0;0;0]);
[y_nu2, t_nu2, ~] = lsim(sys_nu2, n_in, t, [0;0]);
[y_nu3, t_nu3, ~] = lsim(sys_nu3, n_in, t, [0;0;0]);

idx = t >= 1.0;
amp_nu2 = (max(y_nu2(idx)) - min(y_nu2(idx)))/2;
amp_nu3 = (max(y_nu3(idx)) - min(y_nu3(idx)))/2;
amp_nx2 = (max(y_nx2(idx)) - min(y_nx2(idx)))/2;
amp_nx3 = (max(y_nx3(idx)) - min(y_nx3(idx)))/2;
fprintf('\n16Hz 噪声稳态幅值:\n');
fprintf('  n->u   : 二阶 %.4f | 三阶 %.6f\n', amp_nu2, amp_nu3);
fprintf('  n->x_p : 二阶 %.6f | 三阶 %.6f\n', amp_nx2, amp_nx3);

figure('Name','时域: n -> u');
plot(t_nu2, y_nu2, 'b', 'LineWidth',1.2); hold on;
plot(t_nu3, y_nu3, 'r--', 'LineWidth',1.2);
xlabel('t (s)'); ylabel('u'); title('16Hz 噪声 n->u');
legend('二阶','三阶'); grid on;

figure('Name','时域: n -> x_p');
plot(t_nx2, y_nx2, 'b', 'LineWidth',1.2); hold on;
plot(t_nx3, y_nx3, 'r--', 'LineWidth',1.2);
xlabel('t (s)'); ylabel('x_p'); title('16Hz 噪声 n->x_p');
legend('二阶','三阶'); grid on;

%% ==================== 6. 低频扰动抑制 ====================
d_low = ones(size(t));
[y_d2, t_d2, ~] = lsim(sys_d2, d_low, t, [0;0]);
[y_d3, t_d3, ~] = lsim(sys_d3, d_low, t, [0;0;0]);
figure('Name','时域: d -> x_p');
plot(t_d2, y_d2, 'b', 'LineWidth',1.5); hold on;
plot(t_d3, y_d3, 'r--', 'LineWidth',1.5);
xlabel('t (s)'); ylabel('x_p'); title('常值扰动 d=1');
legend('二阶','三阶'); grid on;

%% ==================== 7. 无振荡验证 ====================
[y0_2, t0_2, ~] = initial(ss(Ac2,[],Cc2,0), [1;0], t);
[y0_3, t0_3, ~] = initial(ss(Ac3,[],Cc3,0), [1;0;0], t);
figure('Name','时域: 无振荡');
plot(t0_2, y0_2, 'b', 'LineWidth',1.5); hold on;
plot(t0_3, y0_3, 'r--', 'LineWidth',1.5);
xlabel('t (s)'); ylabel('x_p'); title('初始误差 x_p(0)=1');
legend('二阶','三阶'); grid on;