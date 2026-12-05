%% ============================================================
%  FILTRUM - Phase 6 : Modélisation Simulink de la chaîne complète
%  Voix + secteur + ton 1 kHz -> FIR passe-bande -> Notch 1 kHz
%% ============================================================
clear; clc; close all;
warning('off', 'all');
if ~exist('figures', 'dir'), mkdir('figures'); end

load('data/signaux.mat');
F = load('data/fir_resultats.mat');
I = load('data/iir_resultats.mat');
snr_dB = @(s, n) 10*log10(sum(s.^2) / sum(n.^2));

% Paramètres utilisés par le modèle Simulink
b_fir   = F.b;                    % coefficients FIR (phase 2)
bt      = I.sos_t(1:3);           % numérateur du notch 1 kHz (phase 3)
at      = I.sos_t(4:6);           % dénominateur du notch 1 kHz
Ts      = 1/fs;                   % période d'échantillonnage
voix_in = [t, x];                 % signal propre : [temps, valeurs]

%% 1) Construction automatique du modèle
mdl = 'filtrum';
if bdIsLoaded(mdl), close_system(mdl, 0); end
if exist([mdl '.slx'], 'file'), delete([mdl '.slx']); end
new_system(mdl);
open_system(mdl);

% Source : voix propre
add_block('simulink/Sources/From Workspace', [mdl '/Voix'], ...
    'VariableName', 'voix_in', 'SampleTime', 'Ts', 'Interpolate', 'off', ...
    'OutputAfterFinalValue', 'Holding final value');

% Sources de bruit : secteur (50/100/150 Hz) + ton 1 kHz
freqs = [50 100 150 1000];
amps  = [0.20 0.10 0.05 0.15];
noms_sin = {'Secteur 50 Hz', 'Secteur 100 Hz', 'Secteur 150 Hz', 'Ton 1 kHz'};
for i = 1:4
    add_block('simulink/Sources/Sine Wave', [mdl '/' noms_sin{i}], ...
        'Amplitude', num2str(amps(i)), ...
        'Frequency', sprintf('2*pi*%d', freqs(i)), ...
        'SampleTime', 'Ts');
end

% Addition voix + bruits
add_block('simulink/Math Operations/Sum', [mdl '/Somme'], 'Inputs', '+++++');

% Chaîne de traitement
add_block('simulink/Discrete/Discrete FIR Filter', [mdl '/FIR passe-bande'], ...
    'Coefficients', 'b_fir');
add_block('simulink/Discrete/Discrete Filter', [mdl '/Notch 1 kHz'], ...
    'Numerator', 'bt', 'Denominator', 'at');

% Sorties
add_block('simulink/Sinks/To Workspace', [mdl '/Sortie'], ...
    'VariableName', 'y_sim', 'SaveFormat', 'Array');
add_block('simulink/Sinks/To Workspace', [mdl '/Entree bruitee'], ...
    'VariableName', 'x_mix_sim', 'SaveFormat', 'Array');
add_block('simulink/Sinks/Scope', [mdl '/Scope'], 'NumInputPorts', '2');

% Connexions
add_line(mdl, 'Voix/1', 'Somme/1', 'autorouting', 'on');
for i = 1:4
    add_line(mdl, [noms_sin{i} '/1'], sprintf('Somme/%d', i+1), 'autorouting', 'on');
end
add_line(mdl, 'Somme/1',           'FIR passe-bande/1', 'autorouting', 'on');
add_line(mdl, 'FIR passe-bande/1', 'Notch 1 kHz/1',     'autorouting', 'on');
add_line(mdl, 'Notch 1 kHz/1',     'Sortie/1',          'autorouting', 'on');
add_line(mdl, 'Somme/1',           'Entree bruitee/1',  'autorouting', 'on');
add_line(mdl, 'Somme/1',           'Scope/1',           'autorouting', 'on');
add_line(mdl, 'Notch 1 kHz/1',     'Scope/2',           'autorouting', 'on');

Simulink.BlockDiagram.arrangeSystem(mdl);     % mise en page automatique

% Paramètres de simulation : pas fixe discret = Ts
set_param(mdl, 'Solver', 'FixedStepDiscrete', 'FixedStep', 'Ts', ...
               'StopTime', sprintf('%.10g', (N-1)/fs));
save_system(mdl);

% Image du modèle pour le rapport
print(['-s' mdl], '-dpng', '-r150', 'figures/fig17_modele_simulink.png');

%% 2) Simulation
fprintf('Simulation en cours...\n');
out = sim(mdl);
y_sim     = squeeze(out.y_sim);
x_mix_sim = squeeze(out.x_mix_sim);

%% 3) Validation : Simulink vs script MATLAB
x_mix = x + b_secteur + b_ton;                           % même entrée en MATLAB
y_ref = filter(bt, at, filter(b_fir, 1, x_mix));         % même chaîne en MATLAB

n = min([length(y_sim), length(y_ref)]);
err_in  = max(abs(x_mix_sim(1:n) - x_mix(1:n)));
err_out = max(abs(y_sim(1:n)     - y_ref(1:n)));

fprintf('\n--- Validation Simulink / MATLAB ---\n');
fprintf('Échantillons simulés          : %d\n', length(y_sim));
fprintf('Erreur max sur l''entrée       : %.3e\n', err_in);
fprintf('Erreur max sur la sortie      : %.3e\n', err_out);
if err_out < 1e-9
    fprintf('=> Modèle Simulink validé (résultats identiques au script)\n');
end

% SNR de la chaîne complète
bruit_total = b_secteur + b_ton;
ys = filter(bt, at, filter(b_fir, 1, x));
yn = filter(bt, at, filter(b_fir, 1, bruit_total));
fprintf('\n--- SNR de la chaîne complète ---\n');
fprintf('Entrée : %6.2f dB\n', snr_dB(x, bruit_total));
fprintf('Sortie : %6.2f dB\n', snr_dB(ys, yn));

audiowrite('data/simulink_sortie.wav', y_sim(1:n), fs);
save('data/simulink_resultats.mat', 'y_sim', 'y_ref', 'x_mix', 'b_fir', 'bt', 'at', 'err_out');

%% 4) Figure : comparaison Simulink / MATLAB
tz = (0:n-1)'/fs;
zoom_idx = tz >= 2 & tz <= 2.05;                  % zoom sur 50 ms
figure('Name', 'Validation Simulink', 'Position', [100 100 900 600]);
tiledlayout(2, 1);
nexttile;
plot(tz(zoom_idx), y_ref(zoom_idx), 'LineWidth', 2); hold on;
plot(tz(zoom_idx), y_sim(zoom_idx), '--', 'LineWidth', 1.5);
title('Sortie : script MATLAB vs modèle Simulink (zoom 50 ms)');
xlabel('Temps (s)'); ylabel('Amplitude');
legend('MATLAB', 'Simulink'); grid on;
nexttile;
plot(tz, y_sim(1:n) - y_ref(1:n));
title(sprintf('Erreur Simulink - MATLAB (max = %.2e)', err_out));
xlabel('Temps (s)'); ylabel('Erreur'); grid on;
exportgraphics(gcf, 'figures/fig18_validation_simulink.png', 'Resolution', 150);

%% 5) Figure : spectre avant / après la chaîne
m  = 2:floor(n/2);
fa = (m - 1) * fs / n;
X0 = abs(fft(x_mix(1:n))) / n;
X1 = abs(fft(y_sim(1:n))) / n;
figure('Name', 'Spectre chaîne Simulink', 'Position', [150 100 900 420]);
plot(fa, 20*log10(X0(m) + 1e-12)); hold on;
plot(fa, 20*log10(X1(m) + 1e-12));
set(gca, 'XScale', 'log'); xlim([20 fs/2]); grid on;
title('Spectre avant / après la chaîne Simulink (FIR + Notch 1 kHz)');
xlabel('Fréquence (Hz)'); ylabel('|X(f)| (dB)');
legend('Entrée (secteur + ton)', 'Sortie Simulink', 'Location', 'southwest');
exportgraphics(gcf, 'figures/fig19_spectre_simulink.png', 'Resolution', 150);

disp('Phase 6 terminée.');

%% 6) Écoute
sons = {
    'Entrée : voix + secteur + ton 1 kHz',  x_mix
    'Sortie du modèle Simulink',            y_sim(1:n)
};
for k = 1:size(sons, 1)
    s = 0.9 * sons{k, 2} / max(abs(sons{k, 2}));
    fprintf('▶ %d/%d : %s\n', k, size(sons, 1), sons{k, 1});
    playblocking(audioplayer(s, fs));
    pause(0.7);
end