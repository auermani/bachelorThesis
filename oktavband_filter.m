function y = oktavband_filter(x, fs, fc)
%OKTAVBAND_FILTER  Oktavbandfilter (Butterworth, 6. Ordnung) fuer ein Band.
%   y = oktavband_filter(x, fs, fc) filtert das Signal x (Spaltenvektor)
%   mit einem Bandpass um die Mittenfrequenz fc. Die Bandgrenzen liegen bei
%   fc/sqrt(2) und fc*sqrt(2). Butterworth 3. Ordnung pro Flanke ergibt
%   einen Bandpass 6. Ordnung, wie er fuer Oktavfilter ueblich ist
%   (vgl. IEC 61260). Das Filter ist kausal (filter, nicht filtfilt), damit
%   der zeitliche Verlauf fuer EDT, C50 und C80 nicht verschmiert wird.
%
%   fc = 0 bedeutet "breitbandig": Bandpass von 125 Hz/sqrt(2) bis
%   4 kHz*sqrt(2), also genau der Bereich der Oktaven 125 Hz bis 4 kHz.
%
%   Benoetigt die Signal Processing Toolbox (butter, zp2sos, sosfilt).

if fc == 0
    fu = 125 / sqrt(2);
    fo = 4000 * sqrt(2);
else
    fu = fc / sqrt(2);
    fo = fc * sqrt(2);
end
fo = min(fo, 0.45 * fs);                 % Sicherheitsabstand zu fs/2

% Als Pol-Nullstellen-Form entwerfen und in Biquads (SOS) umwandeln.
% Das ist bei tiefen Baendern (63/125 Hz bei 48 kHz) numerisch stabil,
% die direkte [b,a]-Form waere es nicht.
[z, p, k] = butter(3, [fu fo] / (fs/2), 'bandpass');
sos = zp2sos(z, p, k);
y = sosfilt(sos, x(:));
end
