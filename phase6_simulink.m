%% ============================================================
%  FILTRUM - Phase 6: Simulink model of the complete chain
%  Voice + mains hum + 1 kHz tone -> band-pass FIR -> 1 kHz Notch
%% ============================================================
clear; clc; close all;
warning('off', 'all');
if ~exist('figures', 'dir'), mkdir('figures'); end

load('data/signaux.mat');
F = load('data/fir_resultats.mat');
I = load('data/iir_resultats.mat');
snr_dB = @(s, n) 10*log10(sum(s.^2) / sum(n.^2));

% Parameters used by the Simulink model
b_fir   = F.b;                    % FIR coefficients (phase 2)
bt      = I.sos_t(1:3);           % 1 kHz notch numerator (phase 3)
at      = I.sos_t(4:6);           % 1 kHz notch denominator
Ts      = 1/fs;                   % sampling period
voix_in = [t, x];                 % clean signal: [time, values]

%% 1) Automatic model construction
mdl = 'filtrum';
if bdIsLoaded(mdl), close_system(mdl, 0); end
if exist([mdl '.slx'], 'file'), delete([mdl '.slx']); end
new_system(mdl);
open_system(mdl);

% Source: clean voice
add_block('simulink/Sources/From Workspace', [mdl '/Voice'], ...
    'VariableName', 'voix_in', 'SampleTime', 'Ts', 'Interpolate', 'off', ...
    'OutputAfterFinalValue', 'Holding final value');

% Noise sources: mains hum (50/100/150 Hz) + 1 kHz tone
freqs = [50 100 150 1000];
amps  = [0.20 0.10 0.05 0.15];
noms_sin = {'Mains 50 Hz', 'Mains 100 Hz', 'Mains 150 Hz', 'Tone 1 kHz'};
for i = 1:4
    add_block('simulink/Sources/Sine Wave', [mdl '/' noms_sin{i}], ...
        'Amplitude', num2str(amps(i)), ...
        'Frequency', sprintf('2*pi*%d', freqs(i)), ...
        'SampleTime', 'Ts');
end

% Sum voice + noises
add_block('simulink/Math Operations/Sum', [mdl '/Sum'], 'Inputs', '+++++');

% Processing chain
add_block('simulink/Discrete/Discrete FIR Filter', [mdl '/Band-pass FIR'], ...
    'Coefficients', 'b_fir');
add_block('simulink/Discrete/Discrete Filter', [mdl '/Notch 1 kHz'], ...
    'Numerator', 'bt', 'Denominator', 'at');

% Outputs
add_block('simulink/Sinks/To Workspace', [mdl '/Output'], ...
    'VariableName', 'y_sim', 'SaveFormat', 'Array');
add_block('simulink/Sinks/To Workspace', [mdl '/Noisy input'], ...
    'VariableName', 'x_mix_sim', 'SaveFormat', 'Array');
add_block('simulink/Sinks/Scope', [mdl '/Scope'], 'NumInputPorts', '2');

% Connections
add_line(mdl, 'Voice/1', 'Sum/1', 'autorouting', 'on');
for i = 1:4
    add_line(mdl, [noms_sin{i} '/1'], sprintf('Sum/%d', i+1), 'autorouting', 'on');
end
add_line(mdl, 'Sum/1',             'Band-pass FIR/1',   'autorouting', 'on');
add_line(mdl, 'Band-pass FIR/1',   'Notch 1 kHz/1',     'autorouting', 'on');
add_line(mdl, 'Notch 1 kHz/1',     'Output/1',          'autorouting', 'on');
add_line(mdl, 'Sum/1',             'Noisy input/1',     'autorouting', 'on');
add_line(mdl, 'Sum/1',             'Scope/1',           'autorouting', 'on');
add_line(mdl, 'Notch 1 kHz/1',     'Scope/2',           'autorouting', 'on');

Simulink.BlockDiagram.arrangeSystem(mdl);     % automatic layout

% Simulation parameters: discrete fixed step = Ts
set_param(mdl, 'Solver', 'FixedStepDiscrete', 'FixedStep', 'Ts', ...
               'StopTime', sprintf('%.10g', (N-1)/fs));
save_system(mdl);

% Model image for the report
print(['-s' mdl], '-dpng', '-r150', 'figures/fig17_modele_simulink.png');

%% 2) Simulation
fprintf('Running simulation...\n');
out = sim(mdl);
y_sim     = squeeze(out.y_sim);
x_mix_sim = squeeze(out.x_mix_sim);

%% 3) Validation: Simulink vs MATLAB script
x_mix = x + b_secteur + b_ton;                           % same input in MATLAB
y_ref = filter(bt, at, filter(b_fir, 1, x_mix));         % same chain in MATLAB

n = min([length(y_sim), length(y_ref)]);
err_in  = max(abs(x_mix_sim(1:n) - x_mix(1:n)));
err_out = max(abs(y_sim(1:n)     - y_ref(1:n)));

fprintf('\n--- Simulink / MATLAB validation ---\n');
fprintf('Simulated samples         : %d\n', length(y_sim));
fprintf('Max error on the input    : %.3e\n', err_in);
fprintf('Max error on the output   : %.3e\n', err_out);
if err_out < 1e-9
    fprintf('=> Simulink model validated (results identical to the script)\n');
end

% SNR of the complete chain
bruit_total = b_secteur + b_ton;
ys = filter(bt, at, filter(b_fir, 1, x));
yn = filter(bt, at, filter(b_fir, 1, bruit_total));
fprintf('\n--- SNR of the complete chain ---\n');
fprintf('Input  : %6.2f dB\n', snr_dB(x, bruit_total));
fprintf('Output : %6.2f dB\n', snr_dB(ys, yn));

audiowrite('data/simulink_sortie.wav', y_sim(1:n), fs);
save('data/simulink_resultats.mat', 'y_sim', 'y_ref', 'x_mix', 'b_fir', 'bt', 'at', 'err_out');

%% 4) Figure: Simulink / MATLAB comparison
tz = (0:n-1)'/fs;
zoom_idx = tz >= 2 & tz <= 2.05;                  % 50 ms zoom
figure('Name', 'Simulink validation', 'Position', [100 100 900 600]);
tiledlayout(2, 1);
nexttile;
plot(tz(zoom_idx), y_ref(zoom_idx), 'LineWidth', 2); hold on;
plot(tz(zoom_idx), y_sim(zoom_idx), '--', 'LineWidth', 1.5);
title('Output: MATLAB script vs Simulink model (50 ms zoom)');
xlabel('Time (s)'); ylabel('Amplitude');
legend('MATLAB', 'Simulink'); grid on;
nexttile;
plot(tz, y_sim(1:n) - y_ref(1:n));
title(sprintf('Simulink - MATLAB error (max = %.2e)', err_out));
xlabel('Time (s)'); ylabel('Error'); grid on;
exportgraphics(gcf, 'figures/fig18_validation_simulink.png', 'Resolution', 150);

%% 5) Figure: spectrum before / after the chain
m  = 2:floor(n/2);
fa = (m - 1) * fs / n;
X0 = abs(fft(x_mix(1:n))) / n;
X1 = abs(fft(y_sim(1:n))) / n;
figure('Name', 'Simulink chain spectrum', 'Position', [150 100 900 420]);
plot(fa, 20*log10(X0(m) + 1e-12)); hold on;
plot(fa, 20*log10(X1(m) + 1e-12));
set(gca, 'XScale', 'log'); xlim([20 fs/2]); grid on;
title('Spectrum before / after the Simulink chain (FIR + 1 kHz Notch)');
xlabel('Frequency (Hz)'); ylabel('|X(f)| (dB)');
legend('Input (mains + tone)', 'Simulink output', 'Location', 'southwest');
exportgraphics(gcf, 'figures/fig19_spectre_simulink.png', 'Resolution', 150);

disp('Phase 6 complete.');

%% 6) Playback
sons = {
    'Input: voice + mains hum + 1 kHz tone',  x_mix
    'Simulink model output',                  y_sim(1:n)
};
for k = 1:size(sons, 1)
    s = 0.9 * sons{k, 2} / max(abs(sons{k, 2}));
    fprintf('▶ %d/%d : %s\n', k, size(sons, 1), sons{k, 1});
    playblocking(audioplayer(s, fs));
    pause(0.7);
end
