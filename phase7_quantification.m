%% ============================================================
%  FILTRUM - Phase 7 : Effet de la quantification (virgule fixe)
%% ============================================================
clear; clc; close all;
warning('off', 'all');
if ~exist('figures', 'dir'), mkdir('figures'); end

load('data/signaux.mat');
F = load('data/fir_resultats.mat');
I = load('data/iir_resultats.mat');
snr_dB = @(s, n) 10*log10(sum(s.^2) / sum(n.^2));
nfft = 8192;

%% 1) FIR : quantification des coefficients
b_fir = F.b;
bits_fir = [6 8 12 16];
f_test = [50 100 150];

figure('Name', 'FIR quantifié', 'Position', [100 100 950 500]);
[H, f] = freqz(b_fir, 1, nfft, fs);
plot(f, 20*log10(abs(H) + 1e-12), 'k', 'LineWidth', 2, 'DisplayName', 'Double précision'); hold on;

att50 = zeros(size(bits_fir)); plancher = zeros(size(bits_fir)); snr_fq = zeros(size(bits_fir));
bande_coupee = (f < 230) | (f > 3600);
for k = 1:numel(bits_fir)
    bq = qfix(b_fir, bits_fir(k));
    Hq = freqz(bq, 1, nfft, fs);
    plot(f, 20*log10(abs(Hq) + 1e-12), 'LineWidth', 1.1, ...
         'DisplayName', sprintf('%d bits', bits_fir(k)));
    Hf = freqz(bq, 1, [50 51], fs);
    att50(k)    = 20*log10(abs(Hf(1)));
    plancher(k) = max(20*log10(abs(Hq(bande_coupee)) + 1e-12));
    snr_fq(k)   = snr_dB(filter(bq, 1, x), filter(bq, 1, b_secteur));
end
xlabel('Fréquence (Hz)'); ylabel('|H(f)| (dB)');
title('FIR passe-bande : effet du nombre de bits des coefficients');
legend('Location', 'southeast'); grid on; xlim([0 5000]); ylim([-110 5]);
exportgraphics(gcf, 'figures/fig20_fir_quantifie.png', 'Resolution', 150);

T_fir = table(bits_fir', att50', plancher', snr_fq', ...
    'VariableNames', {'Bits', 'Attenuation_50Hz_dB', 'Pire_bande_coupee_dB', 'SNR_secteur_dB'});
fprintf('--- FIR quantifié (double précision : SNR secteur = %.1f dB) ---\n', F.snr_out(2));
disp(T_fir);

%% 2) IIR Butterworth : forme directe vs cellules du 2nd ordre (SOS)
sos_bw = I.sos_bw;
[b_df, a_df] = sos2tf(sos_bw);            % même filtre écrit en un seul bloc (forme directe)
bits_iir = [8 10 12 16];
r_df = zeros(size(bits_iir)); r_sos = zeros(size(bits_iir));

for k = 1:numel(bits_iir)
    B = bits_iir(k);
    aq = qfix(a_df, B);
    r_df(k) = max(abs(roots(aq)));                     % pôles de la forme directe
    sq = sos_bw;
    for s = 1:size(sos_bw, 1)
        sq(s, 1:3) = qfix(sos_bw(s, 1:3), B);
        sq(s, 4:6) = qfix(sos_bw(s, 4:6), B);
    end
    p = [];
    for s = 1:size(sq, 1), p = [p; roots(sq(s, 4:6))]; end %#ok<AGROW>
    r_sos(k) = max(abs(p));
end
etat = @(r) string(ifelse_txt(r));
T_iir = table(bits_iir', r_df', etat(r_df)', r_sos', etat(r_sos)', ...
    'VariableNames', {'Bits', 'Pole_max_FormeDirecte', 'Etat_FormeDirecte', 'Pole_max_SOS', 'Etat_SOS'});
fprintf('\n--- IIR Butterworth : stabilité après quantification ---\n');
fprintf('(pôle max en double précision : %.4f)\n', max(abs(roots(a_df))));
disp(T_iir);

figure('Name', 'Stabilité IIR', 'Position', [150 100 900 450]);
bar(bits_iir, [r_df' r_sos']); hold on;
yline(1, 'r--', 'Limite de stabilité |p| = 1', 'LineWidth', 2, 'LabelHorizontalAlignment', 'left');
xlabel('Nombre de bits des coefficients'); ylabel('Module maximal des pôles');
title('IIR Butterworth ordre 8 : forme directe vs SOS');
legend('Forme directe (1 bloc)', 'SOS (4 blocs du 2nd ordre)', 'Location', 'northeast');
ylim([0.9 max([r_df r_sos 1.05]) + 0.05]); grid on;
exportgraphics(gcf, 'figures/fig21_iir_stabilite.png', 'Resolution', 150);

%% 3) Notch 1 kHz quantifié
bits_n = [8 12 16];
sos_t = I.sos_t;
nfft_n = 65536;
[Hn, fn] = freqz(sos_t(1:3), sos_t(4:6), nfft_n, fs);
figure('Name', 'Notch quantifié', 'Position', [200 100 900 450]);
plot(fn, 20*log10(abs(Hn) + 1e-12), 'k', 'LineWidth', 2, 'DisplayName', 'Double précision'); hold on;
prof = zeros(size(bits_n)); snr_nq = zeros(size(bits_n));
for k = 1:numel(bits_n)
    bq = qfix(sos_t(1:3), bits_n(k)); aq = qfix(sos_t(4:6), bits_n(k));
    Hq = freqz(bq, aq, nfft_n, fs);
    plot(fn, 20*log10(abs(Hq) + 1e-12), 'LineWidth', 1.2, 'DisplayName', sprintf('%d bits', bits_n(k)));
    Hf = freqz(bq, aq, [1000 1001], fs);
    prof(k)   = 20*log10(abs(Hf(1)));
    snr_nq(k) = snr_dB(filter(bq, aq, x), filter(bq, aq, b_ton));
end
xlim([800 1200]); ylim([-80 5]); grid on;
xlabel('Fréquence (Hz)'); ylabel('|H(f)| (dB)');
title('Notch 1 kHz : effet de la quantification');
legend('Location', 'southwest');
exportgraphics(gcf, 'figures/fig22_notch_quantifie.png', 'Resolution', 150);

T_notch = table(bits_n', prof', snr_nq', ...
    'VariableNames', {'Bits', 'Attenuation_1kHz_dB', 'SNR_ton_dB'});
fprintf('\n--- Notch 1 kHz quantifié (double précision : SNR = %.1f dB) ---\n', I.snr_notch(3));
disp(T_notch);

%% 4) Quantification du signal (convertisseur analogique-numérique)
bits_s = 4:2:16;
sqnr = zeros(size(bits_s));
xs = x / max(abs(x)) * 0.99;                       % pleine échelle
for k = 1:numel(bits_s)
    xq = qfix_signal(xs, bits_s(k));
    sqnr(k) = snr_dB(xs, xq - xs);
end
figure('Name', 'SQNR', 'Position', [250 100 850 450]);
plot(bits_s, sqnr, 'o-', 'LineWidth', 2, 'MarkerSize', 8); hold on;
plot(bits_s, 6.02*bits_s + 1.76, '--', 'LineWidth', 1.5);
xlabel('Nombre de bits du signal'); ylabel('SQNR (dB)');
title('Bruit de quantification du signal : règle des 6 dB par bit');
legend('Voix quantifiée (mesuré)', 'Théorie sinus : 6.02 B + 1.76', 'Location', 'northwest');
grid on;
exportgraphics(gcf, 'figures/fig23_sqnr.png', 'Resolution', 150);

fprintf('\n--- Quantification du signal (SQNR) ---\n');
disp(table(bits_s', sqnr', 'VariableNames', {'Bits', 'SQNR_dB'}));

save('data/quantif_resultats.mat', 'T_fir', 'T_iir', 'T_notch', 'bits_s', 'sqnr');
disp('Phase 7 terminée.');

%% 5) Écoute
b6  = qfix(b_fir, 6);  b16 = qfix(b_fir, 16);
sons = {
    'Secteur filtré - FIR 16 bits',   filter(b16, 1, x_secteur)
    'Secteur filtré - FIR 6 bits',    filter(b6,  1, x_secteur)
    'Voix quantifiée sur 16 bits',    qfix_signal(xs, 16)
    'Voix quantifiée sur 4 bits',     qfix_signal(xs, 4)
};
for k = 1:size(sons, 1)
    s = 0.9 * sons{k, 2} / max(abs(sons{k, 2}));
    fprintf('▶ %d/%d : %s\n', k, size(sons, 1), sons{k, 1});
    playblocking(audioplayer(s, fs));
    pause(0.7);
end

%% ===== Fonctions (doivent rester à la fin du fichier) =====
function cq = qfix(c, B)
    % Quantifie des coefficients sur B bits en virgule fixe signée.
    % Les bits entiers sont choisis selon la plus grande valeur absolue.
    m  = max(abs(c(:)));
    Ie = max(0, ceil(log2(m + eps)));       % bits de partie entière
    Fb = B - 1 - Ie;                        % bits de partie fractionnaire
    cq = round(c * 2^Fb) / 2^Fb;
end

function xq = qfix_signal(x, B)
    % Quantifie un signal dans [-1, 1[ sur B bits (comme un CAN)
    q  = 2^(B-1);
    xq = max(min(round(x * q), q - 1), -q) / q;
end

function s = ifelse_txt(r)
    s = repmat("Stable", size(r));
    s(r >= 1) = "INSTABLE";
end