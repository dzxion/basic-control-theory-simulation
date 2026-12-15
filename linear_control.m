%% 积分器闭环：二阶LPF (fc=80Hz) 强滤波 + 50ms + 无振荡
clear; clc; close all;

%% ==================== 1. 仿真与噪声 ====================
t = 0:0.00005:0.2;
f_noise = 500;                 % Hz 高频测量噪声
w_noise = 2*pi*f_noise;

%% ==================== 2. 二阶PI（对比） ====================
lambda = 100;                  % 主导极点 -> 约 40ms 收敛
kp2 = 2*lambda;  ki2 = lambda^2;   % 200, 10000
Ac2 = [-kp2, -ki2; 1, 0];
Ec2 = [1;0]; Cc2 = [1,0]; Bn2 = [-kp2;0];
sys_d2  = ss(Ac2,Ec2,Cc2,0);
sys_n2  = ss(Ac2,Bn2,Cc2,0);
sys_nu2 = ss(Ac2,Bn2,[-kp2,-ki2],-kp2);

%% ==================== 3. 四阶系统：PI + 二阶LPF (fc=80Hz) ====================
f_f = 80;                      % LPF 截止频率 (Hz)  <-- 修改为80Hz
w_f = 2*pi*f_f;                % rad/s
zeta = 1.0;                    % 临界阻尼，无超调/无振荡

kp4 = kp2; ki4 = ki2;

Ae = [0,          0,          1,        0;
      1,          0,          0,        0;
      0,          0,          0,        1;
      -w_f^2*kp4, -w_f^2*ki4, -w_f^2,  -2*zeta*w_f];
Ee = [1;0;0;0];
Ce = [1,0,0,0];
Cu = [0,0,1,0];
Bn = [0;0;0;-w_f^2*kp4];

sys_d4  = ss(Ae,Ee,Ce,0);
sys_n4  = ss(Ae,Bn,Ce,0);
sys_nu4 = ss(Ae,Bn,Cu,0);

fprintf('================ 四阶系统参数 ================\n');
fprintf('LPF 截止频率 : %.2f Hz (w_f=%.2f rad/s), zeta=%.2f\n', f_f, w_f, zeta);
fprintf('kp=%.4f, ki=%.4f\n', kp4, ki4);
fprintf('==============================================\n\n');

disp('二阶极点:'); disp(eig(Ac2));
disp('四阶极点:'); disp(eig(Ae));

%% ==================== 4. 频域分析 ====================
opts = bodeoptions; opts.FreqUnits='Hz'; opts.Grid='on'; opts.XLim=[1e0,1e4];

figure('Name','Bode(Hz): n -> u');
bode(sys_nu2,'b', sys_nu4,'r--', opts);
legend('二阶 PI','四阶 PI+2阶LPF(80Hz)'); title('噪声 n -> 控制量 u'); grid on;

f_h=[1000,10000]; w_h=2*pi*f_h;
[mag2,~]=bode(sys_nu2,w_h); mag2=squeeze(mag2);
[mag4,~]=bode(sys_nu4,w_h); mag4=squeeze(mag4);
slope2=20*log10(mag2(2)/mag2(1))/log10(f_h(2)/f_h(1));
slope4=20*log10(mag4(2)/mag4(1))/log10(f_h(2)/f_h(1));
fprintf('[n->u] 高频斜率: 二阶 %.1f dB/dec | 四阶 %.1f dB/dec\n', slope2, slope4);

figure('Name','Bode(Hz): n -> x_p');
bode(sys_n2,'b', sys_n4,'r--', opts);
legend('二阶','四阶'); title('噪声 n -> 输出 x_p'); grid on;

figure('Name','Bode(Hz): d -> x_p');
bode(sys_d2,'b', sys_d4,'r--', opts);
legend('二阶','四阶'); title('扰动 d -> 输出 x_p'); grid on;

%% ==================== 5. 时域：500Hz 噪声 ====================
n_in = sin(w_noise*t);
[y_nx2,~,~] = lsim(sys_n2, n_in, t, [0;0]);
[y_nx4,~,~] = lsim(sys_n4, n_in, t, zeros(4,1));
[y_nu2,~,~] = lsim(sys_nu2, n_in, t, [0;0]);
[y_nu4,~,~] = lsim(sys_nu4, n_in, t, zeros(4,1));

idx = t>=0.1;
amp_nu2=(max(y_nu2(idx))-min(y_nu2(idx)))/2;
amp_nu4=(max(y_nu4(idx))-min(y_nu4(idx)))/2;
amp_nx2=(max(y_nx2(idx))-min(y_nx2(idx)))/2;
amp_nx4=(max(y_nx4(idx))-min(y_nx4(idx)))/2;
fprintf('\n%dHz 噪声稳态幅值:\n', f_noise);
fprintf('  n->u   : 二阶 %.4f | 四阶 %.6f\n', amp_nu2, amp_nu4);
fprintf('  n->x_p : 二阶 %.6f | 四阶 %.6f\n', amp_nx2, amp_nx4);

figure('Name','时域: n -> u');
plot(t, y_nu2,'b', t, y_nu4,'r--','LineWidth',1.2);
xlabel('t(s)'); ylabel('u'); title(sprintf('%dHz 噪声 n->u', f_noise));
legend('二阶','四阶'); grid on;

figure('Name','时域: n -> x_p');
plot(t, y_nx2,'b', t, y_nx4,'r--','LineWidth',1.2);
xlabel('t(s)'); ylabel('x_p'); title(sprintf('%dHz 噪声 n->x_p', f_noise));
legend('二阶','四阶'); grid on;

%% ==================== 6. 低频扰动 & 无振荡 50ms ====================
d_low=ones(size(t));
[y_d2,~,~]=lsim(sys_d2,d_low,t,[0;0]);
[y_d4,~,~]=lsim(sys_d4,d_low,t,zeros(4,1));
figure('Name','时域: d -> x_p');
plot(t,y_d2,'b',t,y_d4,'r--','LineWidth',1.5);
xlabel('t(s)'); ylabel('x_p'); title('常值扰动 d=1'); legend('二阶','四阶'); grid on;

[y0_2,~,~]=initial(ss(Ac2,[],Cc2,0),[1;0],t);
[y0_4,~,~]=initial(ss(Ae,[],Ce,0),[1;0;0;0],t);
figure('Name','时域: 无振荡 & 50ms');
plot(t,y0_2,'b',t,y0_4,'r--','LineWidth',1.5); hold on;
xline(0.05,'k--','50ms');
xlabel('t(s)'); ylabel('x_p'); title('初始误差 x_p(0)=1'); legend('二阶','四阶','50ms'); grid on;