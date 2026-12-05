%% ============================================================
%  FILTRUM - Phase 1 : Acquisition, ajout de bruit et visualisation
%  Projet 8 : Réduction du bruit dans un signal audio
%% ============================================================
clear; clc; close all;

%% 1) Chargement du signal propre
[x, fs] = audioread('data/voix_propre.wav');

% Si le fichier est stéréo, on le convertit en mono
if size(x, 2) > 1
    x = mean(x, 2);
end

% On ramène la fréquence d'échantillonnage à 16 kHz si besoin
if fs ~= 16000
    x  = resample(x, 16000, fs);
    fs = 16000;
end

% Normalisation : amplitude max = 0.5 (pour éviter la saturation)
x = 0.5 * x / max(abs(x));

N = length(x);              % nombre d'échantillons
t = (0:N-1)' / fs;          % vecteur temps (s)

fprintf('--- Description du signal ---\n');
fprintf('Fréquence d''échantillonnage : %d Hz\n', fs);
fprintf('Nombre d''échantillons      : %d\n', N);
fprintf('Durée                      : %.2f s\n', N/fs);
fprintf('Fréquence de Nyquist       : %d Hz\n\n', fs/2);

%% 2) Création des 3 types de bruit
rng(0);                     % pour avoir toujours le même bruit

% (a) Bruit blanc gaussien avec un SNR de 5 dB
SNR_cible = 5;
Px = mean(x.^2);                                % puissance du signal
b_blanc = sqrt(Px / 10^(SNR_cible/10)) * randn(N, 1);

% (b) Bruit du secteur : 50 Hz + harmoniques 100 Hz et 150 Hz
b_secteur = 0.20*sin(2*pi*50*t) + 0.10*sin(2*pi*100*t) + 0.05*sin(2*pi*150*t);

% (c) Ton parasite pur à 1 kHz
b_ton = 0.15 * sin(2*pi*1000*t);

% Signaux bruités
x_blanc   = x + b_blanc;
x_secteur = x + b_secteur;
x_ton     = x + b_ton;

% Calcul du SNR de chaque signal bruité
snr_dB = @(s, b) 10*log10(sum(s.^2) / sum(b.^2));
fprintf('--- SNR des signaux bruités ---\n');
fprintf('Bruit blanc   : %6.2f dB\n', snr_dB(x, b_blanc));
fprintf('Bruit secteur : %6.2f dB\n', snr_dB(x, b_secteur));
fprintf('Ton 1 kHz     : %6.2f dB\n\n', snr_dB(x, b_ton));

% Sauvegarde des fichiers audio et des variables (pour les phases suivantes)
audiowrite('data/voix_bruit_blanc.wav',   x_blanc,   fs);
audiowrite('data/voix_bruit_secteur.wav', x_secteur, fs);
audiowrite('data/voix_bruit_ton.wav',     x_ton,     fs);
save('data/signaux.mat', 'x', 'fs', 't', 'N', ...
     'b_blanc', 'b_secteur', 'b_ton', 'x_blanc', 'x_secteur', 'x_ton');

signaux = {x, x_blanc, x_secteur, x_ton};
noms    = {'Signal propre', 'Bruit blanc (SNR 5 dB)', ...
           'Bruit secteur 50 Hz + harmoniques', 'Ton parasite 1 kHz'};

%% 3) Figure 1 : domaine temporel
figure('Name', 'Domaine temporel', 'Position', [100 100 900 700]);
tiledlayout(4, 1);
for k = 1:4
    nexttile;
    plot(t, signaux{k});
    title(noms{k});
    xlabel('Temps (s)'); ylabel('Amplitude');
    ylim([-1 1]); grid on;
end
exportgraphics(gcf, 'figures/fig1_temporel.png', 'Resolution', 150);

%% 4) Figure 2 : spectre (FFT)
figure('Name', 'Spectre FFT', 'Position', [150 100 900 700]);
tiledlayout(4, 1);
moitie = 2:floor(N/2);              % on garde les fréquences positives
f = (moitie - 1) * fs / N;          % axe des fréquences (Hz)
for k = 1:4
    X = abs(fft(signaux{k})) / N;   % module de la FFT
    nexttile;
    semilogx(f, 20*log10(X(moitie) + 1e-12));
    title(['Spectre - ' noms{k}]);
    xlabel('Fréquence (Hz)'); ylabel('|X(f)| (dB)');
    xlim([20 fs/2]); grid on;
end
exportgraphics(gcf, 'figures/fig2_fft.png', 'Resolution', 150);

%% 5) Figure 3 : spectrogramme
figure('Name', 'Spectrogrammes', 'Position', [200 100 900 700]);
tiledlayout(2, 2);
for k = 1:4
    nexttile;
    spectrogram(signaux{k}, hamming(512), 384, 1024, fs, 'yaxis');
    title(noms{k});
end
exportgraphics(gcf, 'figures/fig3_spectrogramme.png', 'Resolution', 150);

disp('Phase 1 terminée : fichiers audio, signaux.mat et figures enregistrés.');

%% 6) Écoute automatique
sons = {
    'Signal propre',             x
    'Bruit blanc (SNR 5 dB)',    x_blanc
    'Bruit secteur 50 Hz',       x_secteur
    'Ton parasite 1 kHz',        x_ton
    };
for k = 1:size(sons, 1)
    s = 0.9 * sons{k, 2} / max(abs(sons{k, 2}));
    fprintf('▶ %d/%d : %s\n', k, size(sons, 1), sons{k, 1});
    playblocking(audioplayer(s, fs));
    pause(0.7);
end