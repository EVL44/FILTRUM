%% ============================================================
%  FILTRUM - Phase 4: Adaptive LMS filtering (noise cancellation)
%% ============================================================
clear; clc; close all;
if ~exist('figures', 'dir'), mkdir('figures'); end

load('data/signaux.mat');
F = load('data/fir_resultats.mat');
snr_dB = @(s, n) 10*log10(sum(s.^2) / sum(n.^2));

%% 1) Scenario: active noise cancellation with 2 microphones
rng(1);
h_path = [0.9; 0.5; -0.3; 0.2; -0.1];   % unknown acoustic path (noise -> primary mic)
v0 = randn(N, 1);                       % white noise source

% Set the level to get an input SNR of 5 dB
SNR_cible = 5;
Px    = mean(x.^2);
alpha = sqrt(Px / 10^(SNR_cible/10) / mean(filter(h_path, 1, v0).^2));
v     = alpha * v0;                     % reference mic: noise only
b_lms = filter(h_path, 1, v);           % noise reaching the primary mic
d     = x + b_lms;                      % primary mic: voice + noise

fprintf('--- ANC scenario ---\n');
fprintf('SNR at the primary mic : %.2f dB\n\n', snr_dB(x, b_lms));

%% 2) NLMS for 3 step sizes mu
L   = 32;                               % number of adaptive filter coefficients
mus = [0.001 0.01 0.1];
E   = cell(1, 3);
W   = cell(1, 3);
snr_tot  = zeros(1, 3);
snr_conv = zeros(1, 3);                 % SNR after the 1st second (converged filter)

for k = 1:3
    [E{k}, W{k}] = nlms(d, v, L, mus(k));
    r = E{k} - x;                       % residual noise at the output
    snr_tot(k)  = snr_dB(x, r);
    snr_conv(k) = snr_dB(x(fs+1:end), r(fs+1:end));
end

Resultats_LMS = table(mus', snr_tot', snr_conv', ...
    'VariableNames', {'mu', 'SNR_out_total_dB', 'SNR_after_convergence_dB'});
disp('--- NLMS results (L = 32) ---');
disp(Resultats_LMS);

[~, ib] = max(snr_tot);                 % best mu
e_best  = E{ib};

% Comparison with the phase 2 FIR on the same signal
y_fir_d = filter(F.b, 1, d);
snr_fir_d = snr_dB(filter(F.b, 1, x), filter(F.b, 1, b_lms));
fprintf('Same signal - band-pass FIR : %.2f dB\n', snr_fir_d);
fprintf('Same signal - NLMS (mu = %g) : %.2f dB\n\n', mus(ib), snr_tot(ib));

audiowrite('data/lms_entree.wav', d,      fs);
audiowrite('data/lms_sortie.wav', e_best, fs);
save('data/lms_resultats.mat', 'd', 'v', 'b_lms', 'h_path', 'e_best', ...
     'mus', 'snr_tot', 'snr_conv', 'L', 'W', 'ib', 'snr_fir_d');

%% 3) Figure: convergence vs mu
figure('Name', 'NLMS convergence', 'Position', [100 100 900 450]);
fen = round(0.1 * fs);                  % 100 ms moving average
hold on;
plot(t, 10*log10(movmean(b_lms.^2, fen)), 'k', 'DisplayName', 'Noise before filtering');
for k = 1:3
    plot(t, 10*log10(movmean((E{k} - x).^2, fen) + 1e-12), ...
         'DisplayName', sprintf('NLMS residual, \\mu = %g', mus(k)));
end
xlabel('Time (s)'); ylabel('Power (dB)');
title('NLMS convergence: residual noise power');
legend('Location', 'southwest'); grid on;
exportgraphics(gcf, 'figures/fig12_lms_convergence.png', 'Resolution', 150);

%% 4) Figure: learned coefficients vs true path
figure('Name', 'Coefficients', 'Position', [150 100 800 400]);
stem(0:9, [h_path; zeros(5,1)], 'filled', 'LineWidth', 1.5); hold on;
stem(0:9, W{ib}(1:10), 'LineWidth', 1.2);
xlabel('Coefficient index'); ylabel('Value');
title(sprintf('True acoustic path vs learned coefficients (\\mu = %g)', mus(ib)));
legend('True path h', 'NLMS coefficients w'); grid on;
exportgraphics(gcf, 'figures/fig13_lms_coefficients.png', 'Resolution', 150);

%% 5) Figure: time domain
figure('Name', 'LMS time domain', 'Position', [200 100 900 650]);
tiledlayout(3, 1);
nexttile; plot(t, x);      title('Clean signal');                 ylim([-1 1]); grid on;
nexttile; plot(t, d);      title('Primary mic (voice + noise)');  ylim([-1 1]); grid on;
nexttile; plot(t, e_best); title('NLMS output');                  ylim([-1 1]); grid on;
xlabel('Time (s)');
exportgraphics(gcf, 'figures/fig14_lms_temporel.png', 'Resolution', 150);

%% 6) Figure: spectrograms before / FIR / NLMS
figure('Name', 'LMS spectrograms', 'Position', [250 100 1200 400]);
tiledlayout(1, 3);
nexttile; spectrogram(d,       hamming(512), 384, 1024, fs, 'yaxis'); title('Before');
nexttile; spectrogram(y_fir_d, hamming(512), 384, 1024, fs, 'yaxis'); title('After FIR');
nexttile; spectrogram(e_best,  hamming(512), 384, 1024, fs, 'yaxis'); title('After NLMS');
exportgraphics(gcf, 'figures/fig15_lms_spectrogramme.png', 'Resolution', 150);

disp('Phase 4 complete.');

%% 7) Automatic playback
sons = {
    'Clean signal (reference)',    x
    'Primary mic - before',        d
    'After band-pass FIR',         y_fir_d
    'After NLMS',                  e_best
};
for k = 1:size(sons, 1)
    s = 0.9 * sons{k, 2} / max(abs(sons{k, 2}));
    fprintf('▶ %d/%d : %s\n', k, size(sons, 1), sons{k, 1});
    playblocking(audioplayer(s, fs));
    pause(0.7);
end

%% ===== NLMS function (must stay at the end of the file) =====
function [e, w] = nlms(d, u, L, mu)
    % d  : primary mic signal (voice + noise)
    % u  : reference mic signal (noise only)
    % L  : number of coefficients ; mu : step size (0 < mu < 2)
    N = length(d);
    w = zeros(L, 1);             % filter coefficients (initially 0)
    buf = zeros(L, 1);           % last L reference samples
    e = zeros(N, 1);
    for n = 1:N
        buf  = [u(n); buf(1:end-1)];               % shift the buffer
        y    = w' * buf;                           % noise estimate
        e(n) = d(n) - y;                           % error = cleaned signal
        w    = w + mu * e(n) * buf / (1e-6 + buf' * buf);   % NLMS update
    end
end
