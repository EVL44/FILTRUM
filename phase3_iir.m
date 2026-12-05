%% ============================================================
%  FILTRUM - Phase 3 : Filtres IIR (Butterworth + Notch)
%% ============================================================
clear; clc; close all;
warning('off', 'all');

if ~exist('figures', 'dir'), mkdir('figures'); end

load('data/signaux.mat');
F = load('data/fir_resultats.mat');      % résultats de la phase 2
b_fir   = F.b;
snr_fir = F.snr_out;
y_fir   = F.y_fir;

snr_dB = @(s, n) 10*log10(sum(s.^2) / sum(n.^2));
nfft = 8192;

%% 1) Filtre IIR Butterworth passe-bande (300 - 3400 Hz)
ordre_bw = 4;                                  % prototype d'ordre 4 -> passe-bande d'ordre 8
[z, p, k] = butter(ordre_bw, [300 3400]/(fs/2), 'bandpass');
sos_bw = zp2sos(z, p, k);                      % forme en cellules du 2nd ordre (plus stable)

fprintf('--- Filtre IIR Butterworth ---\n');
fprintf('Ordre du filtre passe-bande      : %d\n', 2*ordre_bw);
fprintf('Nombre de coefficients           : IIR = %d  |  FIR = %d\n', ...
        2*(2*ordre_bw + 1), numel(b_fir));
fprintf('Module maximal des pôles         : %.4f  (< 1 => filtre stable)\n\n', max(abs(p)));

%% 2) Comparaison FIR / IIR : module et retard de groupe
[H_fir, f] = freqz(b_fir, 1, nfft, fs);
H_bw       = freqz(sos_bw, nfft, fs);
gd_fir     = grpdelay(b_fir, 1, nfft, fs);

w = 2*pi*f/fs;                                          % pulsation (rad/échantillon)
gd_bw = -diff(unwrap(angle(H_bw))) ./ diff(w);          % retard de groupe de l'IIR

figure('Name', 'FIR vs IIR', 'Position', [100 100 900 650]);
tiledlayout(2, 1);
nexttile;
plot(f, 20*log10(abs(H_fir) + 1e-12), 'LineWidth', 1.2); hold on;
plot(f, 20*log10(abs(H_bw)  + 1e-12), 'LineWidth', 1.2);
xline([300 3400], '--k', 'HandleVisibility', 'off');
title('Module : FIR (ordre 400) vs IIR Butterworth (ordre 8)');
xlabel('Fréquence (Hz)'); ylabel('|H(f)| (dB)');
legend('FIR ordre 400', 'IIR Butterworth ordre 8', 'Location', 'south');
xlim([0 5000]); ylim([-100 5]); grid on;
nexttile;
plot(f, gd_fir, 'LineWidth', 1.2); hold on;
plot(f(1:end-1), gd_bw, 'LineWidth', 1.2);
xline([300 3400], '--k', 'HandleVisibility', 'off');
title('Retard de groupe : constant (FIR) vs variable (IIR)');
xlabel('Fréquence (Hz)'); ylabel('Retard (échantillons)');
legend('FIR', 'IIR Butterworth');
xlim([0 5000]); ylim([0 300]); grid on;
exportgraphics(gcf, 'figures/fig8_fir_vs_iir.png', 'Resolution', 150);

%% 3) Filtres Notch (réjecteurs de fréquence)
Q_h = 10;                     % facteur de qualité pour le secteur
Q_t = 30;                     % facteur de qualité pour le ton 1 kHz
f_h = [50 100 150];

sos_h = zeros(3, 6);          % cascade de 3 notch : 50, 100 et 150 Hz
for i = 1:3
    w0 = f_h(i) / (fs/2);
    [bn, an] = iirnotch(w0, w0/Q_h);
    sos_h(i, :) = [bn an];
end

w0 = 1000 / (fs/2);
[bt, at] = iirnotch(w0, w0/Q_t);   % notch à 1 kHz
sos_t = [bt at];

nfft_n = 65536;                    % haute résolution pour voir les notch étroits
[H_h, fn] = freqz(sos_h, nfft_n, fs);
H_t       = freqz(bt, at, nfft_n, fs);

figure('Name', 'Filtres Notch', 'Position', [150 100 1000 420]);
tiledlayout(1, 2);
nexttile;
plot(fn, 20*log10(abs(H_h) + 1e-12), 'LineWidth', 1.2); grid on;
title('Cascade de notch 50 / 100 / 150 Hz (Q = 10)');
xlabel('Fréquence (Hz)'); ylabel('|H(f)| (dB)'); xlim([0 400]); ylim([-60 5]);
nexttile;
plot(fn, 20*log10(abs(H_t) + 1e-12), 'LineWidth', 1.2); grid on;
title('Notch 1 kHz (Q = 30)');
xlabel('Fréquence (Hz)'); ylabel('|H(f)| (dB)'); xlim([700 1300]); ylim([-60 5]);
exportgraphics(gcf, 'figures/fig9_notch.png', 'Resolution', 150);

%% 4) Pôles et zéros
figure('Name', 'Pôles et zéros', 'Position', [200 100 1000 450]);
tiledlayout(1, 2);
nexttile; zplane(z, p);   title('Pôles / zéros - Butterworth passe-bande');
nexttile; zplane(bt, at); title('Pôles / zéros - Notch 1 kHz');
exportgraphics(gcf, 'figures/fig10_poles_zeros.png', 'Resolution', 150);

%% 5) Filtrage et calcul du SNR
bruits  = {b_blanc, b_secteur, b_ton};
bruites = {x_blanc, x_secteur, x_ton};
noms    = {'Bruit blanc', 'Bruit secteur', 'Ton 1 kHz'};

snr_in    = zeros(1, 3);
snr_bw    = zeros(1, 3);
snr_notch = NaN(1, 3);         % pas de notch pour le bruit blanc
y_bw      = cell(1, 3);
y_notch   = cell(1, 3);

ys_bw = sosfilt(sos_bw, x);    % voix en sortie du Butterworth
for k = 1:3
    snr_in(k) = snr_dB(x, bruits{k});
    y_bw{k}   = sosfilt(sos_bw, bruites{k});
    snr_bw(k) = snr_dB(ys_bw, sosfilt(sos_bw, bruits{k}));
end

% Notch secteur appliqué au signal "secteur"
y_notch{2}   = sosfilt(sos_h, x_secteur);
snr_notch(2) = snr_dB(sosfilt(sos_h, x), sosfilt(sos_h, b_secteur));

% Notch 1 kHz appliqué au signal "ton"
y_notch{3}   = sosfilt(sos_t, x_ton);
snr_notch(3) = snr_dB(sosfilt(sos_t, x), sosfilt(sos_t, b_ton));

Comparaison = table(noms', snr_in', snr_fir', snr_bw', snr_notch', ...
    'VariableNames', {'Bruit', 'SNR_entree', 'FIR_400', 'IIR_Butterworth', 'Notch'});
disp('--- SNR de sortie (dB) ---');
disp(Comparaison);

% Sauvegarde audio des meilleurs résultats
audiowrite('data/iir_blanc.wav',     y_bw{1},    fs);
audiowrite('data/notch_secteur.wav', y_notch{2}, fs);
audiowrite('data/notch_ton.wav',     y_notch{3}, fs);

save('data/iir_resultats.mat', 'sos_bw', 'sos_h', 'sos_t', ...
     'y_bw', 'y_notch', 'snr_bw', 'snr_notch');

%% 6) Spectres : avant / FIR / meilleur IIR
y_best   = {y_bw{1}, y_notch{2}, y_notch{3}};
nom_best = {'IIR Butterworth', 'Notch 50/100/150 Hz', 'Notch 1 kHz'};

m  = 2:floor(N/2);
fa = (m - 1) * fs / N;
figure('Name', 'Spectres FIR vs IIR', 'Position', [250 100 900 750]);
tiledlayout(3, 1);
for k = 1:3
    X0 = abs(fft(bruites{k})) / N;
    X1 = abs(fft(y_fir{k}))   / N;
    X2 = abs(fft(y_best{k}))  / N;
    nexttile;
    plot(fa, 20*log10(X0(m) + 1e-12)); hold on;
    plot(fa, 20*log10(X1(m) + 1e-12));
    plot(fa, 20*log10(X2(m) + 1e-12));
    set(gca, 'XScale', 'log'); xlim([20 fs/2]); grid on;
    title(['Spectres - ' noms{k}]);
    xlabel('Fréquence (Hz)'); ylabel('|X(f)| (dB)');
    legend('Avant', 'FIR', nom_best{k}, 'Location', 'southwest');
end
exportgraphics(gcf, 'figures/fig11_spectres_iir.png', 'Resolution', 150);

disp('Phase 3 terminée.');

%% 7) Écoute automatique : avant / FIR / IIR
sons = {
    'Ton 1 kHz - avant',                 x_ton
    'Ton 1 kHz - après FIR',             y_fir{3}
    'Ton 1 kHz - après Notch',           y_notch{3}
    'Bruit secteur - avant',             x_secteur
    'Bruit secteur - après Notch',       y_notch{2}
    'Bruit blanc - avant',               x_blanc
    'Bruit blanc - après Butterworth',   y_bw{1}
    };
for k = 1:size(sons, 1)
    s = 0.9 * sons{k, 2} / max(abs(sons{k, 2}));
    fprintf('▶ %d/%d : %s\n', k, size(sons, 1), sons{k, 1});
    playblocking(audioplayer(s, fs));
    pause(0.7);
end