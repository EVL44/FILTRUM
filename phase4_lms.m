%% ============================================================
%  FILTRUM - Phase 4 : Filtrage adaptatif LMS (annulation de bruit)
%% ============================================================
clear; clc; close all;
if ~exist('figures', 'dir'), mkdir('figures'); end

load('data/signaux.mat');
F = load('data/fir_resultats.mat');
snr_dB = @(s, n) 10*log10(sum(s.^2) / sum(n.^2));

%% 1) Scénario : annulation active de bruit avec 2 microphones
rng(1);
h_path = [0.9; 0.5; -0.3; 0.2; -0.1];   % trajet acoustique inconnu (bruit -> micro principal)
v0 = randn(N, 1);                       % source de bruit blanc

% Réglage du niveau pour avoir un SNR d'entrée de 5 dB
SNR_cible = 5;
Px    = mean(x.^2);
alpha = sqrt(Px / 10^(SNR_cible/10) / mean(filter(h_path, 1, v0).^2));
v     = alpha * v0;                     % micro de référence : bruit seul
b_lms = filter(h_path, 1, v);           % bruit arrivé au micro principal
d     = x + b_lms;                      % micro principal : voix + bruit

fprintf('--- Scénario ANC ---\n');
fprintf('SNR au micro principal : %.2f dB\n\n', snr_dB(x, b_lms));

%% 2) NLMS pour 3 pas d'adaptation mu
L   = 32;                               % nombre de coefficients du filtre adaptatif
mus = [0.001 0.01 0.1];
E   = cell(1, 3);
W   = cell(1, 3);
snr_tot  = zeros(1, 3);
snr_conv = zeros(1, 3);                 % SNR après la 1ère seconde (filtre convergé)

for k = 1:3
    [E{k}, W{k}] = nlms(d, v, L, mus(k));
    r = E{k} - x;                       % bruit résiduel en sortie
    snr_tot(k)  = snr_dB(x, r);
    snr_conv(k) = snr_dB(x(fs+1:end), r(fs+1:end));
end

Resultats_LMS = table(mus', snr_tot', snr_conv', ...
    'VariableNames', {'mu', 'SNR_sortie_total_dB', 'SNR_apres_convergence_dB'});
disp('--- Résultats NLMS (L = 32) ---');
disp(Resultats_LMS);

[~, ib] = max(snr_tot);                 % meilleur mu
e_best  = E{ib};

% Comparaison avec le FIR de la phase 2 sur le même signal
y_fir_d = filter(F.b, 1, d);
snr_fir_d = snr_dB(filter(F.b, 1, x), filter(F.b, 1, b_lms));
fprintf('Même signal - FIR passe-bande : %.2f dB\n', snr_fir_d);
fprintf('Même signal - NLMS (mu = %g)  : %.2f dB\n\n', mus(ib), snr_tot(ib));

audiowrite('data/lms_entree.wav', d,      fs);
audiowrite('data/lms_sortie.wav', e_best, fs);
save('data/lms_resultats.mat', 'd', 'v', 'b_lms', 'h_path', 'e_best', ...
     'mus', 'snr_tot', 'snr_conv', 'L', 'W', 'ib', 'snr_fir_d');

%% 3) Figure : convergence selon mu
figure('Name', 'Convergence NLMS', 'Position', [100 100 900 450]);
fen = round(0.1 * fs);                  % moyenne glissante sur 100 ms
hold on;
plot(t, 10*log10(movmean(b_lms.^2, fen)), 'k', 'DisplayName', 'Bruit avant filtrage');
for k = 1:3
    plot(t, 10*log10(movmean((E{k} - x).^2, fen) + 1e-12), ...
         'DisplayName', sprintf('Résidu NLMS, \\mu = %g', mus(k)));
end
xlabel('Temps (s)'); ylabel('Puissance (dB)');
title('Convergence du NLMS : puissance du bruit résiduel');
legend('Location', 'southwest'); grid on;
exportgraphics(gcf, 'figures/fig12_lms_convergence.png', 'Resolution', 150);

%% 4) Figure : coefficients appris vs trajet réel
figure('Name', 'Coefficients', 'Position', [150 100 800 400]);
stem(0:9, [h_path; zeros(5,1)], 'filled', 'LineWidth', 1.5); hold on;
stem(0:9, W{ib}(1:10), 'LineWidth', 1.2);
xlabel('Indice du coefficient'); ylabel('Valeur');
title(sprintf('Trajet acoustique réel vs coefficients appris (\\mu = %g)', mus(ib)));
legend('Trajet réel h', 'Coefficients NLMS w'); grid on;
exportgraphics(gcf, 'figures/fig13_lms_coefficients.png', 'Resolution', 150);

%% 5) Figure : domaine temporel
figure('Name', 'LMS temporel', 'Position', [200 100 900 650]);
tiledlayout(3, 1);
nexttile; plot(t, x);      title('Signal propre');               ylim([-1 1]); grid on;
nexttile; plot(t, d);      title('Micro principal (voix + bruit)'); ylim([-1 1]); grid on;
nexttile; plot(t, e_best); title('Sortie NLMS');                 ylim([-1 1]); grid on;
xlabel('Temps (s)');
exportgraphics(gcf, 'figures/fig14_lms_temporel.png', 'Resolution', 150);

%% 6) Figure : spectrogrammes avant / FIR / NLMS
figure('Name', 'LMS spectrogrammes', 'Position', [250 100 1200 400]);
tiledlayout(1, 3);
nexttile; spectrogram(d,       hamming(512), 384, 1024, fs, 'yaxis'); title('Avant');
nexttile; spectrogram(y_fir_d, hamming(512), 384, 1024, fs, 'yaxis'); title('Après FIR');
nexttile; spectrogram(e_best,  hamming(512), 384, 1024, fs, 'yaxis'); title('Après NLMS');
exportgraphics(gcf, 'figures/fig15_lms_spectrogramme.png', 'Resolution', 150);

disp('Phase 4 terminée.');

%% 7) Écoute automatique
sons = {
    'Signal propre (référence)',   x
    'Micro principal - avant',     d
    'Après FIR passe-bande',       y_fir_d
    'Après NLMS',                  e_best
};
for k = 1:size(sons, 1)
    s = 0.9 * sons{k, 2} / max(abs(sons{k, 2}));
    fprintf('▶ %d/%d : %s\n', k, size(sons, 1), sons{k, 1});
    playblocking(audioplayer(s, fs));
    pause(0.7);
end

%% ===== Fonction NLMS (doit rester à la fin du fichier) =====
function [e, w] = nlms(d, u, L, mu)
    % d  : signal du micro principal (voix + bruit)
    % u  : signal du micro de référence (bruit seul)
    % L  : nombre de coefficients ; mu : pas d'adaptation (0 < mu < 2)
    N = length(d);
    w = zeros(L, 1);             % coefficients du filtre (au départ : 0)
    buf = zeros(L, 1);           % L derniers échantillons de la référence
    e = zeros(N, 1);
    for n = 1:N
        buf  = [u(n); buf(1:end-1)];               % décalage du buffer
        y    = w' * buf;                           % estimation du bruit
        e(n) = d(n) - y;                           % erreur = signal nettoyé
        w    = w + mu * e(n) * buf / (1e-6 + buf' * buf);   % mise à jour NLMS
    end
end