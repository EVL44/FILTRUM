%% ============================================================
%  FILTRUM - Phase 1: Acquisition, noise addition and visualization
%  Project 8: Noise reduction in an audio signal
%% ============================================================
clear; clc; close all;

%% 1) Load the clean signal
[x, fs] = audioread('data/voix_propre.wav');

% If the file is stereo, convert it to mono
if size(x, 2) > 1
    x = mean(x, 2);
end

% Resample to 16 kHz if needed
if fs ~= 16000
    x  = resample(x, 16000, fs);
    fs = 16000;
end

% Normalization: max amplitude = 0.5 (to avoid clipping)
x = 0.5 * x / max(abs(x));

N = length(x);              % number of samples
t = (0:N-1)' / fs;          % time vector (s)

fprintf('--- Signal description ---\n');
fprintf('Sampling frequency : %d Hz\n', fs);
fprintf('Number of samples  : %d\n', N);
fprintf('Duration           : %.2f s\n', N/fs);
fprintf('Nyquist frequency  : %d Hz\n\n', fs/2);

%% 2) Create the 3 noise types
rng(0);                     % always generate the same noise

% (a) White Gaussian noise with an SNR of 5 dB
SNR_cible = 5;
Px = mean(x.^2);                                % signal power
b_blanc = sqrt(Px / 10^(SNR_cible/10)) * randn(N, 1);

% (b) Mains hum: 50 Hz + 100 Hz and 150 Hz harmonics
b_secteur = 0.20*sin(2*pi*50*t) + 0.10*sin(2*pi*100*t) + 0.05*sin(2*pi*150*t);

% (c) Pure 1 kHz interfering tone
b_ton = 0.15 * sin(2*pi*1000*t);

% Noisy signals
x_blanc   = x + b_blanc;
x_secteur = x + b_secteur;
x_ton     = x + b_ton;

% SNR of each noisy signal
snr_dB = @(s, b) 10*log10(sum(s.^2) / sum(b.^2));
fprintf('--- SNR of the noisy signals ---\n');
fprintf('White noise   : %6.2f dB\n', snr_dB(x, b_blanc));
fprintf('Mains hum     : %6.2f dB\n', snr_dB(x, b_secteur));
fprintf('1 kHz tone    : %6.2f dB\n\n', snr_dB(x, b_ton));

% Save audio files and variables (for the next phases)
audiowrite('data/voix_bruit_blanc.wav',   x_blanc,   fs);
audiowrite('data/voix_bruit_secteur.wav', x_secteur, fs);
audiowrite('data/voix_bruit_ton.wav',     x_ton,     fs);
save('data/signaux.mat', 'x', 'fs', 't', 'N', ...
     'b_blanc', 'b_secteur', 'b_ton', 'x_blanc', 'x_secteur', 'x_ton');

signaux = {x, x_blanc, x_secteur, x_ton};
noms    = {'Clean signal', 'White noise (SNR 5 dB)', ...
           '50 Hz mains hum + harmonics', '1 kHz interfering tone'};

%% 3) Figure 1: time domain
figure('Name', 'Time domain', 'Position', [100 100 900 700]);
tiledlayout(4, 1);
for k = 1:4
    nexttile;
    plot(t, signaux{k});
    title(noms{k});
    xlabel('Time (s)'); ylabel('Amplitude');
    ylim([-1 1]); grid on;
end
exportgraphics(gcf, 'figures/fig1_temporel.png', 'Resolution', 150);

%% 4) Figure 2: spectrum (FFT)
figure('Name', 'FFT spectrum', 'Position', [150 100 900 700]);
tiledlayout(4, 1);
moitie = 2:floor(N/2);              % keep positive frequencies only
f = (moitie - 1) * fs / N;          % frequency axis (Hz)
for k = 1:4
    X = abs(fft(signaux{k})) / N;   % FFT magnitude
    nexttile;
    semilogx(f, 20*log10(X(moitie) + 1e-12));
    title(['Spectrum - ' noms{k}]);
    xlabel('Frequency (Hz)'); ylabel('|X(f)| (dB)');
    xlim([20 fs/2]); grid on;
end
exportgraphics(gcf, 'figures/fig2_fft.png', 'Resolution', 150);

%% 5) Figure 3: spectrogram
figure('Name', 'Spectrograms', 'Position', [200 100 900 700]);
tiledlayout(2, 2);
for k = 1:4
    nexttile;
    spectrogram(signaux{k}, hamming(512), 384, 1024, fs, 'yaxis');
    title(noms{k});
end
exportgraphics(gcf, 'figures/fig3_spectrogramme.png', 'Resolution', 150);

disp('Phase 1 complete: audio files, signaux.mat and figures saved.');

%% 6) Automatic playback
sons = {
    'Clean signal',              x
    'White noise (SNR 5 dB)',    x_blanc
    '50 Hz mains hum',           x_secteur
    '1 kHz interfering tone',    x_ton
    };
for k = 1:size(sons, 1)
    s = 0.9 * sons{k, 2} / max(abs(sons{k, 2}));
    fprintf('▶ %d/%d : %s\n', k, size(sons, 1), sons{k, 1});
    playblocking(audioplayer(s, fs));
    pause(0.7);
end
