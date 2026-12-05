%% ============================================================
%  FILTRUM - Phase 5 : Comparaison globale des méthodes
%% ============================================================
clear; clc; close all;
if ~exist('figures', 'dir'), mkdir('figures'); end

S  = load('data/signaux.mat');
F  = load('data/fir_resultats.mat');
I  = load('data/iir_resultats.mat');
Lm = load('data/lms_resultats.mat');
snr_dB = @(s, n) 10*log10(sum(s.^2) / sum(n.^2));

%% 1) Tableau récapitulatif des SNR
noms   = {'Bruit blanc'; 'Bruit secteur'; 'Ton 1 kHz'};
snr_in = [snr_dB(S.x, S.b_blanc); snr_dB(S.x, S.b_secteur); snr_dB(S.x, S.b_ton)];

snr_fir   = F.snr_out(:);
snr_bw    = I.snr_bw(:);
snr_notch = I.snr_notch(:);
snr_nlms  = [Lm.snr_tot(Lm.ib); NaN; NaN];   % NLMS testé sur le bruit blanc (2 micros)

T = table(noms, snr_in, snr_fir, snr_bw, snr_notch, snr_nlms, ...
    'VariableNames', {'Bruit', 'Entree', 'FIR', 'Butterworth', 'Notch', 'NLMS'});
disp('--- SNR de sortie (dB) ---');
disp(T);

G = [snr_fir, snr_bw, snr_notch, snr_nlms] - snr_in;   % gains en dB
T_gain = table(noms, G(:,1), G(:,2), G(:,3), G(:,4), ...
    'VariableNames', {'Bruit', 'Gain_FIR', 'Gain_Butterworth', 'Gain_Notch', 'Gain_NLMS'});
disp('--- Gain en SNR (dB) ---');
disp(T_gain);

writetable(T,      'resultats_snr.csv');
writetable(T_gain, 'resultats_gain.csv');

%% 2) Figure : gain en SNR par méthode
figure('Name', 'Comparaison des gains', 'Position', [100 100 900 500]);
G_plot = G;  G_plot(isnan(G_plot)) = 0;     % méthode non applicable -> barre vide
bh = bar(G_plot);
set(gca, 'XTickLabel', noms);
ylabel('Gain en SNR (dB)');
title('Gain en SNR obtenu par chaque méthode');
legend('FIR ordre 400', 'IIR Butterworth ordre 8', 'Notch IIR', 'NLMS (L = 32)', ...
    'Location', 'northeast');
grid on;
for j = 1:numel(bh)                          % valeurs au-dessus des barres
    for i = 1:3
        if ~isnan(G(i, j))
            text(bh(j).XEndPoints(i), max(G_plot(i, j), 0) + 1, ...
                sprintf('%.1f', G(i, j)), 'HorizontalAlignment', 'center', 'FontSize', 9);
        end
    end
end
exportgraphics(gcf, 'figures/fig16_comparaison_gains.png', 'Resolution', 150);

%% 3) Coût de calcul (important pour l'implémentation FPGA)
L = Lm.L;
methode = {'FIR passe-bande'; 'IIR Butterworth'; 'Notch secteur (x3)'; 'Notch 1 kHz'; 'NLMS'};
coeffs  = [numel(F.b); 5*size(I.sos_bw,1); 5*size(I.sos_h,1); 5*size(I.sos_t,1); L];
mult    = [numel(F.b); 5*size(I.sos_bw,1); 5*size(I.sos_h,1); 5*size(I.sos_t,1); 3*L];
phase   = {'Linéaire'; 'Non linéaire'; 'Non linéaire'; 'Non linéaire'; 'Variable'};
stable  = {'Toujours'; 'Si |pôles| < 1'; 'Si |pôles| < 1'; 'Si |pôles| < 1'; 'Si 0 < mu < 2'};

Cout = table(methode, coeffs, mult, phase, stable, ...
    'VariableNames', {'Methode', 'Coefficients', 'Mult_par_echantillon', 'Phase', 'Stabilite'});
disp('--- Coût de calcul ---');
disp(Cout);
writetable(Cout, 'resultats_cout.csv');

%% 4) Conclusion automatique
fprintf('\n--- Meilleure méthode par type de bruit ---\n');
mnames = {'FIR', 'Butterworth', 'Notch', 'NLMS'};
for i = 1:3
    [gmax, j] = max(G(i, :));
    fprintf('%-14s : %-12s (gain = %.1f dB)\n', noms{i}, mnames{j}, gmax);
end
fprintf('\nTableaux exportés : resultats_snr.csv, resultats_gain.csv, resultats_cout.csv\n');
disp('Phase 5 terminée.');

%% 5) Écoute : meilleure méthode pour chaque bruit
sons = {
    'Bruit blanc - avant',            Lm.d
    'Bruit blanc - après NLMS',       Lm.e_best
    'Bruit secteur - avant',          S.x_secteur
    'Bruit secteur - après Notch',    I.y_notch{2}
    'Ton 1 kHz - avant',              S.x_ton
    'Ton 1 kHz - après Notch',        I.y_notch{3}
    };
for k = 1:size(sons, 1)
    s = 0.9 * sons{k, 2} / max(abs(sons{k, 2}));
    fprintf('▶ %d/%d : %s\n', k, size(sons, 1), sons{k, 1});
    playblocking(audioplayer(s, S.fs));
    pause(0.7);
end