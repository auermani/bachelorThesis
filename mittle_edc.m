function m = mittle_edc(kurven, fs)
%MITTLE_EDC  Mittelt mehrere EDCs.
%   m = mittle_edc(kurven, fs)
%
%   kurven : Zelle mit EDCs (linear, jede auf 1 bei t = 0 normiert)
%
%   Gemittelt wird linear (Energie), erst danach in dB umgerechnet. Die
%   Mittelung endet bei der kuerzesten Kurve (= frühester Lundeby-
%   Schnittpunkt), damit keine Kurve vorher "fehlt". Die Streuung wird
%   als Standardabweichung der dB-Werte angegeben.
%
%   m.dB     : gemittelte EDC in dB
%   m.std_dB : Standardabweichung der einzelnen EDCs in dB
%   m.t      : Zeitachse in s

n = min(cellfun(@numel, kurven));
A = zeros(n, numel(kurven));
for k = 1:numel(kurven)
    A(:, k) = kurven{k}(1:n);
end
lin = mean(A, 2);
m.dB = 10*log10(lin / lin(1));
m.std_dB = std(10*log10(A), 0, 2);
m.t = (0:n-1).' / fs;
end
