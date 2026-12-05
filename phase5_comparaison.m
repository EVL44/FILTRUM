%% ============================================================
%  FILTRUM - Phase 5: Overall comparison of the methods
%% ============================================================
clear; clc; close all;
if ~exist('figures', 'dir'), mkdir('figures'); end

S  = load('data/signaux.mat');
F  = load('data/fir_resultats.mat');
I  = load('data/iir_resultats.mat');
Lm = load('data/lms_resultats.mat');
snr_dB = @(s, n) 10*log10(sum(s.^2) / sum(n.^2));

%% 1) SNR summary table
noms   = {'White noise'; 'Mains hum'; '1 kHz tone'};
snr_in = [snr_dB(S.x, S.b_blanc); snr_dB(S.x, S.b_secteur); snr_dB(S.x, S.b_ton)];

snr_fir   = F.snr_out(:);
snr_bw    = I.snr_bw(:);
snr_notch = I.snr_notch(:);
snr_nlms  = [Lm.snr_tot(Lm.ib); NaN; NaN];   % NLMS tested on white noise (2 mics)

T = table(noms, snr_in, snr_fir, snr_bw, snr_notch, snr_nlms, ...
    'VariableNames', {'Noise', 'Input', 'FIR', 'Butterworth', 'Notch', 'NLMS'});
disp('--- Output SNR (dB) ---');
disp(T);

G = [snr_fir, snr_bw, snr_notch, snr_nlms] - snr_in;   % gains in dB
T_gain = table(noms, G(:,1), G(:,2), G(:,3), G(:,4), ...
    'VariableNames', {'Noise', 'Gain_FIR', 'Gain_Butterworth', 'Gain_Notch', 'Gain_NLMS'});
disp('--- SNR gain (dB) ---');
disp(T_gain);

writetable(T,      'resultats_snr.csv');
writetable(T_gain, 'resultats_gain.csv');

%% 2) Figure: SNR gain per method
figure('Name', 'Gain comparison', 'Position', [100 100 900 500]);
G_plot = G;  G_plot(isnan(G_plot)) = 0;     % method not applicable -> empty bar
bh = bar(G_plot);
set(gca, 'XTickLabel', noms);
ylabel('SNR gain (dB)');
title('SNR gain achieved by each method');
legend('FIR order 400', 'IIR Butterworth order 8', 'IIR Notch', 'NLMS (L = 32)', ...
    'Location', 'northeast');
grid on;
for j = 1:numel(bh)                          % values above the bars
    for i = 1:3
        if ~isnan(G(i, j))
            text(bh(j).XEndPoints(i), max(G_plot(i, j), 0) + 1, ...
                sprintf('%.1f', G(i, j)), 'HorizontalAlignment', 'center', 'FontSize', 9);
        end
    end
end
exportgraphics(gcf, 'figures/fig16_comparaison_gains.png', 'Resolution', 150);

%% 3) Computational cost (important for FPGA implementation)
L = Lm.L;
methode = {'Band-pass FIR'; 'IIR Butterworth'; 'Mains notch (x3)'; '1 kHz notch'; 'NLMS'};
coeffs  = [numel(F.b); 5*size(I.sos_bw,1); 5*size(I.sos_h,1); 5*size(I.sos_t,1); L];
mult    = [numel(F.b); 5*size(I.sos_bw,1); 5*size(I.sos_h,1); 5*size(I.sos_t,1); 3*L];
phase   = {'Linear'; 'Nonlinear'; 'Nonlinear'; 'Nonlinear'; 'Variable'};
stable  = {'Always'; 'If |poles| < 1'; 'If |poles| < 1'; 'If |poles| < 1'; 'If 0 < mu < 2'};

Cout = table(methode, coeffs, mult, phase, stable, ...
    'VariableNames', {'Method', 'Coefficients', 'Mult_per_sample', 'Phase', 'Stability'});
disp('--- Computational cost ---');
disp(Cout);
writetable(Cout, 'resultats_cout.csv');

%% 4) Automatic conclusion
fprintf('\n--- Best method per noise type ---\n');
mnames = {'FIR', 'Butterworth', 'Notch', 'NLMS'};
for i = 1:3
    [gmax, j] = max(G(i, :));
    fprintf('%-14s : %-12s (gain = %.1f dB)\n', noms{i}, mnames{j}, gmax);
end
fprintf('\nExported tables: resultats_snr.csv, resultats_gain.csv, resultats_cout.csv\n');
disp('Phase 5 complete.');

%% 5) Playback: best method for each noise
sons = {
    'White noise - before',           Lm.d
    'White noise - after NLMS',       Lm.e_best
    'Mains hum - before',             S.x_secteur
    'Mains hum - after Notch',        I.y_notch{2}
    '1 kHz tone - before',            S.x_ton
    '1 kHz tone - after Notch',       I.y_notch{3}
    };
for k = 1:size(sons, 1)
    s = 0.9 * sons{k, 2} / max(abs(sons{k, 2}));
    fprintf('▶ %d/%d : %s\n', k, size(sons, 1), sons{k, 1});
    playblocking(audioplayer(s, S.fs));
    pause(0.7);
end
