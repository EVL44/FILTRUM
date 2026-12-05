%% ============================================================
%  FILTRUM - Phase 2: FIR band-pass filtering (300 - 3400 Hz)
%% ============================================================
clear; clc; close all;
if ~exist('figures', 'dir'), mkdir('figures'); end

load('data/signaux.mat');   % x, fs, N, t, noises and noisy signals
snr_dB = @(s, b) 10*log10(sum(s.^2) / sum(b.^2));

%% 1) Specifications
f1 = 300;  f2 = 3400;            % telephone band (Hz)
Wn = [f1 f2] / (fs/2);           % normalized frequencies (1 = Nyquist)

%% 2) Effect of the filter order
ordres = [50 150 400];
figure('Name', 'Effect of filter order', 'Position', [100 100 900 450]);
hold on;
for k = 1:numel(ordres)
    bk = fir1(ordres(k), Wn, 'bandpass', hamming(ordres(k)+1));
    [H, f] = freqz(bk, 1, 8192, fs);
    plot(f, 20*log10(abs(H) + 1e-12), 'LineWidth', 1.2, ...
         'DisplayName', sprintf('Order %d', ordres(k)));
end
xline([f1 f2], '--k', 'HandleVisibility', 'off');
xlabel('Frequency (Hz)'); ylabel('|H(f)| (dB)');
title('Effect of the band-pass FIR filter order (Hamming window)');
legend('Location', 'southeast'); grid on;
xlim([0 5000]); ylim([-100 5]);
exportgraphics(gcf, 'figures/fig4_fir_ordres.png', 'Resolution', 150);

%% 3) Selected filter: order 400
ordre = 400;
b = fir1(ordre, Wn, 'bandpass', hamming(ordre+1));

[H, f]   = freqz(b, 1, 8192, fs);
[gd, fg] = grpdelay(b, 1, 8192, fs);

figure('Name', 'Selected FIR filter', 'Position', [150 100 900 700]);
tiledlayout(3, 1);
nexttile;
plot(f, 20*log10(abs(H) + 1e-12)); grid on;
title('Magnitude response (order 400)');
xlabel('Frequency (Hz)'); ylabel('|H(f)| (dB)'); ylim([-100 5]);
nexttile;
plot(f, unwrap(angle(H))); grid on;
title('Phase (linear)'); xlabel('Frequency (Hz)'); ylabel('Phase (rad)');
nexttile;
plot(fg, gd); grid on; ylim([0 ordre]);
title(sprintf('Group delay = %d samples = %.1f ms', ordre/2, ordre/2/fs*1000));
xlabel('Frequency (Hz)'); ylabel('Delay (samples)');
exportgraphics(gcf, 'figures/fig5_fir_reponse.png', 'Resolution', 150);

% Attenuation at the noise frequencies
f_test = [50 100 150 1000];
H_test = freqz(b, 1, f_test, fs);
fprintf('--- FIR filter attenuation ---\n');
for k = 1:numel(f_test)
    fprintf('%5d Hz : %7.1f dB\n', f_test(k), 20*log10(abs(H_test(k))));
end
fprintf('\n');

%% 4) Filter the 3 noisy signals + SNR
bruits  = {b_blanc, b_secteur, b_ton};
bruites = {x_blanc, x_secteur, x_ton};
noms    = {'White noise', 'Mains hum', '1 kHz tone'};
tags    = {'blanc', 'secteur', 'ton'};

ys = filter(b, 1, x);            % "voice" component at the output
y_fir   = cell(1, 3);
snr_in  = zeros(1, 3);
snr_out = zeros(1, 3);

for k = 1:3
    yb = filter(b, 1, bruits{k});          % "noise" component at the output
    y_fir{k} = filter(b, 1, bruites{k});   % filtered noisy signal
    snr_in(k)  = snr_dB(x, bruits{k});
    snr_out(k) = snr_dB(ys, yb);
    audiowrite(sprintf('data/fir_%s.wav', tags{k}), y_fir{k}, fs);
end

Resultats_FIR = table(noms', snr_in', snr_out', (snr_out - snr_in)', ...
    'VariableNames', {'Noise', 'SNR_in_dB', 'SNR_out_dB', 'Gain_dB'});
disp('--- FIR filtering results ---');
disp(Resultats_FIR);

save('data/fir_resultats.mat', 'b', 'ordre', 'y_fir', 'snr_in', 'snr_out');

%% 5) Spectra before / after
m  = 2:floor(N/2);
fa = (m - 1) * fs / N;
figure('Name', 'Spectra before/after FIR', 'Position', [200 100 900 700]);
tiledlayout(3, 1);
for k = 1:3
    X1 = abs(fft(bruites{k})) / N;
    X2 = abs(fft(y_fir{k}))   / N;
    nexttile;
    plot(fa, 20*log10(X1(m) + 1e-12)); hold on;
    plot(fa, 20*log10(X2(m) + 1e-12));
    set(gca, 'XScale', 'log'); xlim([20 fs/2]); grid on;
    title(['Spectrum before / after FIR - ' noms{k}]);
    xlabel('Frequency (Hz)'); ylabel('|X(f)| (dB)');
    legend('Before', 'After FIR', 'Location', 'southwest');
end
exportgraphics(gcf, 'figures/fig6_fir_spectres.png', 'Resolution', 150);

%% 6) White-noise spectrogram before / after
figure('Name', 'FIR spectrogram', 'Position', [250 100 1000 400]);
tiledlayout(1, 2);
nexttile; spectrogram(x_blanc,  hamming(512), 384, 1024, fs, 'yaxis'); title('White noise - before');
nexttile; spectrogram(y_fir{1}, hamming(512), 384, 1024, fs, 'yaxis'); title('White noise - after FIR');
exportgraphics(gcf, 'figures/fig7_fir_spectrogramme.png', 'Resolution', 150);

disp('Phase 2 complete.');

%% 7) Automatic playback: before / after FIR
sons = {
    'Mains hum - before',         x_secteur
    'Mains hum - after FIR',      y_fir{2}
    'White noise - before',       x_blanc
    'White noise - after FIR',    y_fir{1}
    '1 kHz tone - before',        x_ton
    '1 kHz tone - after FIR',     y_fir{3}
    };
for k = 1:size(sons, 1)
    s = 0.9 * sons{k, 2} / max(abs(sons{k, 2}));
    fprintf('▶ %d/%d : %s\n', k, size(sons, 1), sons{k, 1});
    playblocking(audioplayer(s, fs));
    pause(0.7);
end
