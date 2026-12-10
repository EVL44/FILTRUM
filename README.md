<div align="center">

# 🎧 FILTRUM

### Audio noise reduction with digital filters - FIR · IIR · Notch · Adaptive NLMS

*Removing mains hum, parasitic tones and white noise from a real voice recording,<br>
from MATLAB analysis to a validated Simulink model and a fixed-point study for FPGA.*

![MATLAB](https://img.shields.io/badge/MATLAB-R2026a-orange?logo=mathworks&logoColor=white)
![Simulink](https://img.shields.io/badge/Simulink-validated-blue)
![DSP](https://img.shields.io/badge/DSP-FIR%20%7C%20IIR%20%7C%20Notch%20%7C%20NLMS-success)
![Fixed-point](https://img.shields.io/badge/Fixed--point-8%2F12%2F16%20bits-lightgrey)

**Best result: +56 dB SNR gain on mains hum · +34.6 dB on a 1 kHz tone · +16.1 dB on white noise**

</div>

---

## 📌 Overview

FILTRUM is the innovation project of the **FPGA, VHDL & Digital Signal Processing** module
(Master IISE - Computer Engineering & Embedded Systems, Faculty of Sciences Agadir, Ibn Zohr University).

A clean voice is recorded, **three types of controlled noise** are added, and **four filtering
approaches** are designed, applied and compared by **SNR gain**, **voice fidelity** and **computational cost**.
The full chain is then modeled in **Simulink**, validated against the MATLAB scripts, and studied in
**fixed-point arithmetic** to prepare a hardware (FPGA) implementation.

```mermaid
flowchart LR
    A[🎙️ Clean voice<br/>16 kHz] --> B((+))
    N1[White noise] --> B
    N2[Mains hum<br/>50/100/150 Hz] --> B
    N3[Tone 1 kHz] --> B
    B --> C{Spectral analysis<br/>FFT · spectrogram}
    C --> D[FIR band-pass]
    C --> E[IIR Butterworth]
    C --> F[IIR Notch]
    C --> G[Adaptive NLMS]
    D & E & F & G --> H[📊 SNR comparison]
    H --> I[Simulink model<br/>+ validation]
    I --> J[Fixed-point<br/>quantization study]
```

---

## 🔊 Signal & noises

| Item | Details |
|---|---|
| Signal | Real voice recording, mono, **fs = 16 kHz**, 13.8 s (220 960 samples) |
| White noise *(bruit blanc)* | Gaussian, input SNR = **+5.0 dB** - covers all frequencies |
| Mains hum *(bruit secteur)* | 50 Hz + harmonics 100 / 150 Hz - input SNR = **−9.9 dB** |
| Parasitic tone *(ton)* | Pure 1 kHz sine, inside the voice band - input SNR = **−6.2 dB** |

<p align="center">
  <img src="figures/fig2_fft.png" width="85%"><br>
  <em>Spectra: the hum and the tone appear as sharp peaks, white noise raises the whole floor.</em>
</p>

---

## 🧰 Filters implemented

| Method | Design | Order / size | Key property |
|---|---|---|---|
| **FIR band-pass** | Window method (Hamming), 300–3400 Hz | 400 (401 coefficients) | Linear phase, always stable |
| **IIR Butterworth** | Band-pass 300–3400 Hz, second-order sections | 8 | ~20× cheaper than the FIR |
| **IIR Notch** | `iirnotch`, Q = 10 (hum) / Q = 30 (1 kHz) | 2 per notch | Removes one frequency, keeps the voice |
| **NLMS** | Adaptive noise cancellation, 2 microphones | L = 32 taps, μ swept | Learns the noise path, works inside the voice band |

<p align="center">
  <img src="figures/fig4_fir_ordres.png" width="48%">
  <img src="figures/fig8_fir_vs_iir.png" width="48%"><br>
  <em>Left: effect of the FIR order. Right: FIR vs IIR - magnitude and group delay.</em>
</p>

---

## 📊 Results

### Output SNR (dB)

| Noise | Input | FIR | Butterworth | Notch | NLMS |
|---|---:|---:|---:|---:|---:|
| White noise | 5.0 | 6.7 | 6.7 | - | **21.1** |
| Mains hum | −9.9 | **46.1** | 26.4 | 16.8 | - |
| Tone 1 kHz | −6.2 | −8.7 | −8.6 | **28.4** | - |

### SNR gain (dB)

| Noise | FIR | Butterworth | Notch | NLMS | 🏆 Best |
|---|---:|---:|---:|---:|---|
| White noise | +1.7 | +1.7 | - | **+16.1** | NLMS |
| Mains hum | **+56.0** | +36.4 | +26.7 | - | FIR (Notch for fidelity) |
| Tone 1 kHz | −2.5 | −2.4 | **+34.6** | - | Notch |

<p align="center">
  <img src="figures/fig16_comparaison_gains.png" width="80%">
</p>

### Computational cost (per output sample)

| Method | Coefficients | Multiplications | Phase | Stability |
|---|---:|---:|---|---|
| FIR band-pass | 401 | 401 | Linear | Always |
| IIR Butterworth | 20 | 20 | Non-linear | If \|poles\| < 1 |
| Notch ×3 (hum) | 15 | 15 | Non-linear | If \|poles\| < 1 |
| Notch 1 kHz | 5 | 5 | Non-linear | If \|poles\| < 1 |
| NLMS | 32 | ~96 | Adaptive | If 0 < μ < 2 |

### Key takeaways

- 🎯 **Narrowband noise** (hum, tone) → **Notch IIR**: very cheap and leaves the rest of the voice intact.
- 📞 **FIR / Butterworth band-pass** kill the hum but cut the voice below 300 Hz and above 3.4 kHz (the "telephone effect"), and cannot remove a tone *inside* the band.
- 🌫️ **White noise** shares the voice's frequencies, so fixed filters gain only ~1.7 dB. **Adaptive NLMS** gains **+16 dB**, at the cost of a reference microphone.
- ⚙️ **No filter wins everywhere**: analyze the spectrum first, then choose the tool.

<p align="center">
  <img src="figures/fig12_lms_convergence.png" width="48%">
  <img src="figures/fig15_lms_spectrogramme.png" width="48%"><br>
  <em>NLMS convergence for different step sizes μ, and spectrograms before / after FIR / after NLMS.</em>
</p>

---

## 🧩 Simulink model

The complete chain **voice + hum + 1 kHz tone → FIR band-pass → Notch 1 kHz** is built programmatically
(`phase6_simulink.m`), simulated with a fixed-step discrete solver (Ts = 1/16000 s), and **validated
sample-by-sample against the MATLAB script**: the two outputs match to numerical precision.

<p align="center">
  <img src="figures/fig17_modele_simulink.png" width="85%">
</p>

---

## 🔢 Fixed-point quantization

To prepare an FPGA implementation, coefficients and signals are rounded to 4–16 bits:

- **FIR**: fewer bits → the stopband floor rises, but the filter **always stays stable**. 16 bits ≈ double precision.
- **IIR order 8**: as a **single direct-form block**, rounding pushes poles toward |p| ≥ 1 (**instability**). Split into **second-order sections (SOS)**, it stays stable → SOS is the hardware-friendly form.
- **Notch**: low bit-depth makes the notch shallower.
- **Signal (ADC)**: each extra bit adds ~**6 dB** of SQNR.

➡️ Hardware choice: **16-bit coefficients + IIR in SOS form.**

<p align="center">
  <img src="figures/fig21_iir_stabilite.png" width="48%">
  <img src="figures/fig23_sqnr.png" width="48%">
</p>

---

## 📁 Repository structure

```
FILTRUM/
├── phase1_signal.m           # Load voice, add 3 noises, time / FFT / spectrogram
├── phase2_fir.m              # FIR band-pass design, order study, SNR
├── phase3_iir.m              # Butterworth IIR + Notch filters, poles/zeros, SNR
├── phase4_lms.m              # NLMS adaptive noise cancellation, μ study
├── phase5_comparaison.m      # Global SNR comparison + computational cost
├── phase6_simulink.m         # Builds, runs and validates the Simulink model
├── phase7_quantification.m   # Fixed-point study (FIR, IIR direct vs SOS, notch, ADC)
├── ecoute.m                  # Listen to all before / after results
├── filtrum.slx               # Simulink model
├── resultats_*.csv           # Exported result tables
├── data/                     # Clean voice + noisy / filtered .wav files
└── figures/                  # All generated figures (fig1 → fig23)
```

---

## ▶️ How to run

**Requirements:** MATLAB R2024b+ with Simulink, Signal Processing Toolbox, DSP System Toolbox, Fixed-Point Designer.

```matlab
cd FILTRUM
phase1_signal          % must run first: creates data/signaux.mat
phase2_fir
phase3_iir
phase4_lms
phase5_comparaison
phase6_simulink
phase7_quantification
```

Each script generates its figures in `figures/` and **plays the before / after audio** automatically (use headphones for the 50 Hz hum).

---

## 🗺️ Roadmap

- [x] Signal acquisition & spectral analysis
- [x] FIR, IIR Butterworth, Notch, NLMS
- [x] SNR comparison & computational cost
- [x] Simulink model + validation
- [x] Fixed-point quantization study
- [ ] VHDL implementation of the FIR (fixed-point) + testbench (GHDL)
- [ ] Real-time version on embedded hardware

---

## 👥 Authors & Supervision

- **Abdelouahed ID-BOUBRIK** - Master IISE, Faculty of Sciences Agadir
- **Hamza Labbaalli** - Master IISE, Faculty of Sciences Agadir
- **Supervisor:** **Pr. El Farnane** - *FPGA, VHDL & Digital Signal Processing*

**Project**

[![GitHub](https://img.shields.io/badge/GitHub-EVL44-181717?logo=github)](https://github.com/EVL44)

**Abdelouahed**

[![LinkedIn](https://img.shields.io/badge/LinkedIn-abdelouahed--id-0A66C2?logo=linkedin)](https://linkedin.com/in/abdelouahed-id)
[![Portfolio](https://img.shields.io/badge/Portfolio-abdelouahed.vercel.app-black)](https://abdelouahed.vercel.app)

**Hamza Labbaalli - Najzdev**

[![GitHub](https://img.shields.io/badge/GitHub-najzdev-181717?logo=github)](https://github.com/najzdev)
[![LinkedIn](https://img.shields.io/badge/LinkedIn-najzdev-0A66C2?logo=linkedin)](https://linkedin.com/in/najzdev)
[![Website](https://img.shields.io/badge/Website-najz.dev-black)](https://najz.dev)