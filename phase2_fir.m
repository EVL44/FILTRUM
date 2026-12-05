%% ============================================================
%  FILTRUM - Phase 2 : Filtrage FIR passe-bande (300 - 3400 Hz)
%% ============================================================
clear; clc; close all;
if ~exist('figures', 'dir'), mkdir('figures'); end

load('data/signaux.mat');   % x, fs, N, t, bruits et signaux bruités
snr_dB = @(s, b) 10*log10(sum(s.^2) / sum(b.^2));

%% 1) Cahier des charges
f1 = 300;  f2 = 3400;            % bande téléphonique (Hz)
Wn = [f1 f2] / (fs/2);           % fréquences normalisées (1 = Nyquist)

%% 2) Influence de l'ordre du filtre
ordres = [50 150 400];
figure('Name', 'Influence de l''ordre', 'Position', [100 100 900 450]);
hold on;
for k = 1:numel(ordres)
    bk = fir1(ordres(k), Wn, 'bandpass', hamming(ordres(k)+1));
    [H, f] = freqz(bk, 1, 8192, fs);
    plot(f, 20*log10(abs(H) + 1e-12), 'LineWidth', 1.2, ...
         'DisplayName', sprintf('Ordre %d', ordres(k)));
end
xline([f1 f2], '--k', 'HandleVisibility', 'off');
xlabel('Fréquence (Hz)'); ylabel('|H(f)| (dB)');
title('Influence de l''ordre du filtre FIR passe-bande (fenêtre de Hamming)');
legend('Location', 'southeast'); grid on;
xlim([0 5000]); ylim([-100 5]);
exportgraphics(gcf, 'figures/fig4_fir_ordres.png', 'Resolution', 150);

%% 3) Filtre retenu : ordre 400
ordre = 400;
b = fir1(ordre, Wn, 'bandpass', hamming(ordre+1));

[H, f]   = freqz(b, 1, 8192, fs);
[gd, fg] = grpdelay(b, 1, 8192, fs);

figure('Name', 'Filtre FIR retenu', 'Position', [150 100 900 700]);
tiledlayout(3, 1);
nexttile;
plot(f, 20*log10(abs(H) + 1e-12)); grid on;
title('Module de la réponse fréquentielle (ordre 400)');
xlabel('Fréquence (Hz)'); ylabel('|H(f)| (dB)'); ylim([-100 5]);
nexttile;
plot(f, unwrap(angle(H))); grid on;
title('Phase (linéaire)'); xlabel('Fréquence (Hz)'); ylabel('Phase (rad)');
nexttile;
plot(fg, gd); grid on; ylim([0 ordre]);
title(sprintf('Retard de groupe = %d échantillons = %.1f ms', ordre/2, ordre/2/fs*1000));
xlabel('Fréquence (Hz)'); ylabel('Retard (échantillons)');
exportgraphics(gcf, 'figures/fig5_fir_reponse.png', 'Resolution', 150);

% Atténuation aux fréquences des bruits
f_test = [50 100 150 1000];
H_test = freqz(b, 1, f_test, fs);
fprintf('--- Atténuation du filtre FIR ---\n');
for k = 1:numel(f_test)
    fprintf('%5d Hz : %7.1f dB\n', f_test(k), 20*log10(abs(H_test(k))));
end
fprintf('\n');

%% 4) Filtrage des 3 signaux bruités + SNR
bruits  = {b_blanc, b_secteur, b_ton};
bruites = {x_blanc, x_secteur, x_ton};
noms    = {'Bruit blanc', 'Bruit secteur', 'Ton 1 kHz'};
tags    = {'blanc', 'secteur', 'ton'};

ys = filter(b, 1, x);            % partie "voix" en sortie
y_fir   = cell(1, 3);
snr_in  = zeros(1, 3);
snr_out = zeros(1, 3);

for k = 1:3
    yb = filter(b, 1, bruits{k});          % partie "bruit" en sortie
    y_fir{k} = filter(b, 1, bruites{k});   % signal bruité filtré
    snr_in(k)  = snr_dB(x, bruits{k});
    snr_out(k) = snr_dB(ys, yb);
    audiowrite(sprintf('data/fir_%s.wav', tags{k}), y_fir{k}, fs);
end

Resultats_FIR = table(noms', snr_in', snr_out', (snr_out - snr_in)', ...
    'VariableNames', {'Bruit', 'SNR_entree_dB', 'SNR_sortie_dB', 'Gain_dB'});
disp('--- Résultats du filtrage FIR ---');
disp(Resultats_FIR);

save('data/fir_resultats.mat', 'b', 'ordre', 'y_fir', 'snr_in', 'snr_out');

%% 5) Spectres avant / après
m  = 2:floor(N/2);
fa = (m - 1) * fs / N;
figure('Name', 'Spectres avant/après FIR', 'Position', [200 100 900 700]);
tiledlayout(3, 1);
for k = 1:3
    X1 = abs(fft(bruites{k})) / N;
    X2 = abs(fft(y_fir{k}))   / N;
    nexttile;
    plot(fa, 20*log10(X1(m) + 1e-12)); hold on;
    plot(fa, 20*log10(X2(m) + 1e-12));
    set(gca, 'XScale', 'log'); xlim([20 fs/2]); grid on;
    title(['Spectre avant / après FIR - ' noms{k}]);
    xlabel('Fréquence (Hz)'); ylabel('|X(f)| (dB)');
    legend('Avant', 'Après FIR', 'Location', 'southwest');
end
exportgraphics(gcf, 'figures/fig6_fir_spectres.png', 'Resolution', 150);

%% 6) Spectrogramme bruit blanc avant / après
figure('Name', 'Spectrogramme FIR', 'Position', [250 100 1000 400]);
tiledlayout(1, 2);
nexttile; spectrogram(x_blanc,  hamming(512), 384, 1024, fs, 'yaxis'); title('Bruit blanc - avant');
nexttile; spectrogram(y_fir{1}, hamming(512), 384, 1024, fs, 'yaxis'); title('Bruit blanc - après FIR');
exportgraphics(gcf, 'figures/fig7_fir_spectrogramme.png', 'Resolution', 150);

disp('Phase 2 terminée.');

%% 7) Écoute automatique : avant / après FIR
sons = {
    'Bruit secteur - avant',      x_secteur
    'Bruit secteur - après FIR',  y_fir{2}
    'Bruit blanc - avant',        x_blanc
    'Bruit blanc - après FIR',    y_fir{1}
    'Ton 1 kHz - avant',          x_ton
    'Ton 1 kHz - après FIR',      y_fir{3}
    };
for k = 1:size(sons, 1)
    s = 0.9 * sons{k, 2} / max(abs(sons{k, 2}));
    fprintf('▶ %d/%d : %s\n', k, size(sons, 1), sons{k, 1});
    playblocking(audioplayer(s, fs));
    pause(0.7);
end