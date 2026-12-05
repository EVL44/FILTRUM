%% ============================================================
%  FILTRUM - Phase 3: IIR filters (Butterworth + Notch)
%% ============================================================
clear; clc; close all;
warning('off', 'all');

if ~exist('figures', 'dir'), mkdir('figures'); end

load('data/signaux.mat');
F = load('data/fir_resultats.mat');      % results from phase 2
b_fir   = F.b;
snr_fir = F.snr_out;
y_fir   = F.y_fir;

snr_dB = @(s, n) 10*log10(sum(s.^2) / sum(n.^2));
nfft = 8192;

%% 1) IIR Butterworth band-pass filter (300 - 3400 Hz)
ordre_bw = 4;                                  % order-4 prototype -> order-8 band-pass
[z, p, k] = butter(ordre_bw, [300 3400]/(fs/2), 'bandpass');
sos_bw = zp2sos(z, p, k);                      % second-order sections form (more stable)

fprintf('--- IIR Butterworth filter ---\n');
fprintf('Band-pass filter order           : %d\n', 2*ordre_bw);
fprintf('Number of coefficients           : IIR = %d  |  FIR = %d\n', ...
        2*(2*ordre_bw + 1), numel(b_fir));
fprintf('Maximum pole magnitude           : %.4f  (< 1 => stable filter)\n\n', max(abs(p)));

%% 2) FIR / IIR comparison: magnitude and group delay
[H_fir, f] = freqz(b_fir, 1, nfft, fs);
H_bw       = freqz(sos_bw, nfft, fs);
gd_fir     = grpdelay(b_fir, 1, nfft, fs);

w = 2*pi*f/fs;                                          % angular frequency (rad/sample)
gd_bw = -diff(unwrap(angle(H_bw))) ./ diff(w);          % IIR group delay

figure('Name', 'FIR vs IIR', 'Position', [100 100 900 650]);
tiledlayout(2, 1);
nexttile;
plot(f, 20*log10(abs(H_fir) + 1e-12), 'LineWidth', 1.2); hold on;
plot(f, 20*log10(abs(H_bw)  + 1e-12), 'LineWidth', 1.2);
xline([300 3400], '--k', 'HandleVisibility', 'off');
title('Magnitude: FIR (order 400) vs IIR Butterworth (order 8)');
xlabel('Frequency (Hz)'); ylabel('|H(f)| (dB)');
legend('FIR order 400', 'IIR Butterworth order 8', 'Location', 'south');
xlim([0 5000]); ylim([-100 5]); grid on;
nexttile;
plot(f, gd_fir, 'LineWidth', 1.2); hold on;
plot(f(1:end-1), gd_bw, 'LineWidth', 1.2);
xline([300 3400], '--k', 'HandleVisibility', 'off');
title('Group delay: constant (FIR) vs variable (IIR)');
xlabel('Frequency (Hz)'); ylabel('Delay (samples)');
legend('FIR', 'IIR Butterworth');
xlim([0 5000]); ylim([0 300]); grid on;
exportgraphics(gcf, 'figures/fig8_fir_vs_iir.png', 'Resolution', 150);

%% 3) Notch filters (band-stop)
Q_h = 10;                     % quality factor for mains hum
Q_t = 30;                     % quality factor for the 1 kHz tone
f_h = [50 100 150];

sos_h = zeros(3, 6);          % cascade of 3 notches: 50, 100 and 150 Hz
for i = 1:3
    w0 = f_h(i) / (fs/2);
    [bn, an] = iirnotch(w0, w0/Q_h);
    sos_h(i, :) = [bn an];
end

w0 = 1000 / (fs/2);
[bt, at] = iirnotch(w0, w0/Q_t);   % 1 kHz notch
sos_t = [bt at];

nfft_n = 65536;                    % high resolution to see the narrow notches
[H_h, fn] = freqz(sos_h, nfft_n, fs);
H_t       = freqz(bt, at, nfft_n, fs);

figure('Name', 'Notch filters', 'Position', [150 100 1000 420]);
tiledlayout(1, 2);
nexttile;
plot(fn, 20*log10(abs(H_h) + 1e-12), 'LineWidth', 1.2); grid on;
title('50 / 100 / 150 Hz notch cascade (Q = 10)');
xlabel('Frequency (Hz)'); ylabel('|H(f)| (dB)'); xlim([0 400]); ylim([-60 5]);
nexttile;
plot(fn, 20*log10(abs(H_t) + 1e-12), 'LineWidth', 1.2); grid on;
title('1 kHz notch (Q = 30)');
xlabel('Frequency (Hz)'); ylabel('|H(f)| (dB)'); xlim([700 1300]); ylim([-60 5]);
exportgraphics(gcf, 'figures/fig9_notch.png', 'Resolution', 150);

%% 4) Poles and zeros
figure('Name', 'Poles and zeros', 'Position', [200 100 1000 450]);
tiledlayout(1, 2);
nexttile; zplane(z, p);   title('Poles / zeros - Butterworth band-pass');
nexttile; zplane(bt, at); title('Poles / zeros - 1 kHz notch');
exportgraphics(gcf, 'figures/fig10_poles_zeros.png', 'Resolution', 150);

%% 5) Filtering and SNR computation
bruits  = {b_blanc, b_secteur, b_ton};
bruites = {x_blanc, x_secteur, x_ton};
noms    = {'White noise', 'Mains hum', '1 kHz tone'};

snr_in    = zeros(1, 3);
snr_bw    = zeros(1, 3);
snr_notch = NaN(1, 3);         % no notch for white noise
y_bw      = cell(1, 3);
y_notch   = cell(1, 3);

ys_bw = sosfilt(sos_bw, x);    % voice at the Butterworth output
for k = 1:3
    snr_in(k) = snr_dB(x, bruits{k});
    y_bw{k}   = sosfilt(sos_bw, bruites{k});
    snr_bw(k) = snr_dB(ys_bw, sosfilt(sos_bw, bruits{k}));
end

% Mains notch applied to the "mains hum" signal
y_notch{2}   = sosfilt(sos_h, x_secteur);
snr_notch(2) = snr_dB(sosfilt(sos_h, x), sosfilt(sos_h, b_secteur));

% 1 kHz notch applied to the "tone" signal
y_notch{3}   = sosfilt(sos_t, x_ton);
snr_notch(3) = snr_dB(sosfilt(sos_t, x), sosfilt(sos_t, b_ton));

Comparaison = table(noms', snr_in', snr_fir', snr_bw', snr_notch', ...
    'VariableNames', {'Noise', 'SNR_in', 'FIR_400', 'IIR_Butterworth', 'Notch'});
disp('--- Output SNR (dB) ---');
disp(Comparaison);

% Save audio of the best results
audiowrite('data/iir_blanc.wav',     y_bw{1},    fs);
audiowrite('data/notch_secteur.wav', y_notch{2}, fs);
audiowrite('data/notch_ton.wav',     y_notch{3}, fs);

save('data/iir_resultats.mat', 'sos_bw', 'sos_h', 'sos_t', ...
     'y_bw', 'y_notch', 'snr_bw', 'snr_notch');

%% 6) Spectra: before / FIR / best IIR
y_best   = {y_bw{1}, y_notch{2}, y_notch{3}};
nom_best = {'IIR Butterworth', 'Notch 50/100/150 Hz', 'Notch 1 kHz'};

m  = 2:floor(N/2);
fa = (m - 1) * fs / N;
figure('Name', 'Spectra FIR vs IIR', 'Position', [250 100 900 750]);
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
    title(['Spectra - ' noms{k}]);
    xlabel('Frequency (Hz)'); ylabel('|X(f)| (dB)');
    legend('Before', 'FIR', nom_best{k}, 'Location', 'southwest');
end
exportgraphics(gcf, 'figures/fig11_spectres_iir.png', 'Resolution', 150);

disp('Phase 3 complete.');

%% 7) Automatic playback: before / FIR / IIR
sons = {
    '1 kHz tone - before',               x_ton
    '1 kHz tone - after FIR',            y_fir{3}
    '1 kHz tone - after Notch',          y_notch{3}
    'Mains hum - before',                x_secteur
    'Mains hum - after Notch',           y_notch{2}
    'White noise - before',              x_blanc
    'White noise - after Butterworth',   y_bw{1}
    };
for k = 1:size(sons, 1)
    s = 0.9 * sons{k, 2} / max(abs(sons{k, 2}));
    fprintf('▶ %d/%d : %s\n', k, size(sons, 1), sons{k, 1});
    playblocking(audioplayer(s, fs));
    pause(0.7);
end
