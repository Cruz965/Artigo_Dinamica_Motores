%% ========================================================================
%  EXTRACAO COMPLETA DE METRICAS E FIGURAS PADRAO IEEE (Vdc = 900 V)
%  ========================================================================
clc; close all;

% --- Parametros de referencia ---
w_nom          = 181.0;   % Velocidade nominal (rad/s)
Rr_nom         = 1.083;   % Resistencia a frio (ohm)
Rr_quente      = 2.166;   % Resistencia a quente (+100%)
tol_recup_pct  = 0.5;     % Banda de recuperacao de velocidade para Td (% de w_nom)

% --- 1. Localiza as 4 runs no Simulation Data Inspector ---
nomes_runs = {'Nominal', 'Dessintonizado', 'Compensado', 'Termico'};
runs = struct();
allIDs = Simulink.sdi.getAllRunIDs;

for i = 1:length(nomes_runs)
    alvo = nomes_runs{i};
    encontrou = false;
    for k = length(allIDs):-1:1
        r = Simulink.sdi.getRun(allIDs(k));
        if strcmpi(strtrim(r.Name), alvo)
            runs.(alvo) = r;
            encontrou = true;
            break;
        end
    end
    if ~encontrou
        error('Run "%s" nao encontrada no Data Inspector.', alvo);
    end
end

%% --- 2. Extrai sinais de cada run ---
D = struct();
for i = 1:3
    nm = nomes_runs{i};
    r  = runs.(nm);
    [D.(nm).t_Te,  D.(nm).Te]  = pegarSinalExato(r, '<Electromagnetic torque Te (N*m)>');
    [D.(nm).t_wm,  D.(nm).wm]  = pegarSinalExato(r, '<Rotor speed (wm)>');
    [D.(nm).t_psi, D.(nm).psi] = pegarSinalExato(r, 'Hypot:1');
end

% Sinais do observador na run Compensado
[D.Compensado.t_Rr,  D.Compensado.Rr_hat] = pegarSinalExato(runs.Compensado, 'MATLAB Function:1');
[D.Compensado.t_vm,  D.Compensado.psi_vm] = pegarSinalExato(runs.Compensado, 'MATLAB Function:3');
[D.Compensado.t_nm,  D.Compensado.psi_nm] = pegarSinalExato(runs.Compensado, 'MATLAB Function:4');

% Sinais da run Termico
[D.Termico.t_Te,   D.Termico.Te]      = pegarSinalExato(runs.Termico, '<Electromagnetic torque Te (N*m)>');
[D.Termico.t_wm,   D.Termico.wm]      = pegarSinalExato(runs.Termico, '<Rotor speed (wm)>');
[D.Termico.t_psi,  D.Termico.psi]     = pegarSinalExato(runs.Termico, 'Hypot:1');
[D.Termico.t_Rrl,  D.Termico.Rr_real] = pegarSinalExato(runs.Termico, 'MATLAB Function1:2');
[D.Termico.t_Rrh,  D.Termico.Rr_hat]  = pegarSinalExato(runs.Termico, 'MATLAB Function:1');

%% --- 3. Calculo das metricas dos 3 cenarios em degrau ---
% Referencia de fluxo nominal (regime permanente em Carga 2: 1.5 a 1.8 s)
psi_star_c1 = mean(D.Nominal.psi(D.Nominal.t_psi >= 0.90 & D.Nominal.t_psi <= 1.15));
psi_star_c2 = mean(D.Nominal.psi(D.Nominal.t_psi >= 1.50 & D.Nominal.t_psi <= 1.80));

M = struct();
for i = 1:3
    nm = nomes_runs{i};
    s  = D.(nm);

    % Regime Carga 1 (0.90 a 1.15 s)
    Te_c1 = s.Te(s.t_Te >= 0.90 & s.t_Te <= 1.15);
    M.(nm).Tavg_c1 = mean(Te_c1);
    M.(nm).dT_c1   = (max(Te_c1) - min(Te_c1)) / M.(nm).Tavg_c1 * 100;
    M.(nm).J_c1    = mean((Te_c1 - M.(nm).Tavg_c1).^2);
    M.(nm).psi_c1  = mean(s.psi(s.t_psi >= 0.90 & s.t_psi <= 1.15));
    M.(nm).raz_c1  = M.(nm).psi_c1 / psi_star_c1;

    % Regime Carga 2 (1.50 a 1.80 s)
    Te_c2 = s.Te(s.t_Te >= 1.50 & s.t_Te <= 1.80);
    M.(nm).Tavg_c2 = mean(Te_c2);
    M.(nm).dT_c2   = (max(Te_c2) - min(Te_c2)) / M.(nm).Tavg_c2 * 100;
    M.(nm).J_c2    = mean((Te_c2 - M.(nm).Tavg_c2).^2);
    M.(nm).psi_c2  = mean(s.psi(s.t_psi >= 1.50 & s.t_psi <= 1.80));
    M.(nm).raz_c2  = M.(nm).psi_c2 / psi_star_c2;

    % Impact Speed Drop (IEC 60034-34) - Degrau 1 (t = 0.5 s) e Degrau 2 (t = 1.2 s)
    [M.(nm).imp1, M.(nm).dVd1, M.(nm).Td1] = calcImpactDrop(s.t_wm, s.wm, 0.50, 1.18, w_nom, tol_recup_pct);
    [M.(nm).imp2, M.(nm).dVd2, M.(nm).Td2] = calcImpactDrop(s.t_wm, s.wm, 1.20, 1.80, w_nom, tol_recup_pct);
end

% Impressao da Tabela Principal (Carga 2: 18 N.m / Degraus)
fprintf('=================================================================================\n');
fprintf('  TABELA COMPARATIVA - CARGA 2 (18 N.m) E IMPACTOS DE CARGA (Vdc = 900 V)\n');
fprintf('=================================================================================\n');
fprintf('%-30s | %10s | %10s | %10s | %10s\n', 'Metrica', 'Nominal', 'Dessint.', 'Compens.', 'Comp/Dess');
fprintf('---------------------------------------------------------------------------------\n');
imprimirLinha('Delta T (%) [Kimpara]',     M.Nominal.dT_c2,   M.Dessintonizado.dT_c2,   M.Compensado.dT_c2);
imprimirLinha('J_medio (N^2.m^2)',         M.Nominal.J_c2,    M.Dessintonizado.J_c2,    M.Compensado.J_c2);
imprimirLinha('Razao Fluxo Psi_r/Psi_r*',  M.Nominal.raz_c2,  M.Dessintonizado.raz_c2,  M.Compensado.raz_c2);
imprimirLinha('Fluxo Medio (Wb)',          M.Nominal.psi_c2,  M.Dessintonizado.psi_c2,  M.Compensado.psi_c2);
imprimirLinha('w_impact Degrau 1 (%.s)',   M.Nominal.imp1,    M.Dessintonizado.imp1,    M.Compensado.imp1);
imprimirLinha('w_impact Degrau 2 (%.s)',   M.Nominal.imp2,    M.Dessintonizado.imp2,    M.Compensado.imp2);
fprintf('=================================================================================\n');

fprintf('\n--- Detalhes IEC 60034-34 (dVd em %% de w_nom | Td em s) ---\n');
for i = 1:3
    nm = nomes_runs{i};
    fprintf('%-15s | D1: dVd=%.2f%%, Td=%.3fs -> imp=%.2f %%.s | D2: dVd=%.2f%%, Td=%.3fs -> imp=%.2f %%.s\n', ...
        nm, M.(nm).dVd1, M.(nm).Td1, M.(nm).imp1, M.(nm).dVd2, M.(nm).Td2, M.(nm).imp2);
end

fprintf('\n--- Carga 1 (10 N.m, janela 0.90 a 1.15 s) ---\n');
for i = 1:3
    nm = nomes_runs{i};
    fprintf('%-15s | dT=%.2f%% | J=%.2f | Psi_r/Psi_r*=%.4f (%.4f Wb)\n', ...
        nm, M.(nm).dT_c1, M.(nm).J_c1, M.(nm).raz_c1, M.(nm).psi_c1);
end

%% --- 4. Metricas do Observador (Compensado e Termico) ---
Rr_c1 = mean(D.Compensado.Rr_hat(D.Compensado.t_Rr >= 0.90 & D.Compensado.t_Rr <= 1.15));
Rr_c2 = mean(D.Compensado.Rr_hat(D.Compensado.t_Rr >= 1.50 & D.Compensado.t_Rr <= 1.80));
Rr_pk = max(D.Compensado.Rr_hat(D.Compensado.t_Rr >= 0.50));

fprintf('\n=== OBSERVADOR ADALINE - COMPENSADO (Alvo: %.3f ohm) ===\n', Rr_quente);
fprintf('Carga 1 (0.90-1.15 s): %.4f ohm (Erro: %+.2f%%)\n', Rr_c1, (Rr_c1-Rr_quente)/Rr_quente*100);
fprintf('Carga 2 (1.50-1.80 s): %.4f ohm (Erro: %+.2f%%)\n', Rr_c2, (Rr_c2-Rr_quente)/Rr_quente*100);
fprintf('Pico transitorio:      %.4f ohm (Sobressinal: %+.2f%%)\n', Rr_pk, (Rr_pk-Rr_quente)/Rr_quente*100);

% Ensaio Termico
Rr_real_i = interp1(D.Termico.t_Rrl, D.Termico.Rr_real, D.Termico.t_Rrh, 'linear', 'extrap');
idx_t     = D.Termico.t_Rrh >= 0.60 & D.Termico.t_Rrh <= 3.00;
err_t     = D.Termico.Rr_hat(idx_t) - Rr_real_i(idx_t);
rmse_t    = sqrt(mean(err_t.^2));
mae_t     = mean(abs(err_t));
idx_ss_t  = D.Termico.t_Rrh >= 2.60 & D.Termico.t_Rrh <= 3.00;
Rr_ss_t   = mean(D.Termico.Rr_hat(idx_ss_t));
Rr_ref_t  = mean(Rr_real_i(idx_ss_t));
psi_t_ss  = mean(D.Termico.psi(D.Termico.t_psi >= 2.60 & D.Termico.t_psi <= 3.00));
Te_t_ss   = D.Termico.Te(D.Termico.t_Te >= 2.60 & D.Termico.t_Te <= 3.00);
J_t_ss    = mean((Te_t_ss - mean(Te_t_ss)).^2);
dT_t_ss   = (max(Te_t_ss) - min(Te_t_ss)) / mean(Te_t_ss) * 100;

fprintf('\n=== ENSAIO TERMICO EXPONENCIAL (0.60 a 3.00 s) ===\n');
fprintf('RMSE: %.4f ohm (%.2f%% de Rr_nom) | MAE: %.4f ohm\n', rmse_t, rmse_t/Rr_nom*100, mae_t);
fprintf('Regime (2.6-3.0 s): hat=%.4f vs real=%.4f ohm (Erro: %+.2f%%)\n', ...
    Rr_ss_t, Rr_ref_t, (Rr_ss_t-Rr_ref_t)/Rr_ref_t*100);
fprintf('Fluxo final: %.4f Wb (Razao Psi/Psi* = %.4f) | dT=%.2f%% | J=%.2f\n', ...
    psi_t_ss, psi_t_ss/psi_star_c2, dT_t_ss, J_t_ss);

%% --- 5. Geracao das 3 Figuras Padrao IEEE ---
set(0, 'DefaultAxesFontName', 'Times New Roman', 'DefaultAxesFontSize', 10);
set(0, 'DefaultTextFontName', 'Times New Roman');
c_nom  = [0.00 0.45 0.74]; % Azul
c_dess = [0.85 0.33 0.10]; % Laranja/Vermelho
c_comp = [0.47 0.67 0.19]; % Verde
c_roxo = [0.49 0.18 0.56]; % Roxo

% FIGURA 1: Comparativo Dinamico do IFOC (Velocidade, Fluxo e Torque)
f1 = figure('Color', 'w', 'Units', 'centimeters', 'Position', [2 2 16 14]);
subplot(3,1,1); hold on; grid on; box on;
plot(D.Nominal.t_wm,        D.Nominal.wm,        'Color', c_nom,  'LineWidth', 1.2);
plot(D.Dessintonizado.t_wm, D.Dessintonizado.wm, 'Color', c_dess, 'LineWidth', 1.2, 'LineStyle', '--');
plot(D.Compensado.t_wm,     D.Compensado.wm,     'Color', c_comp, 'LineWidth', 1.2);
xlim([0.35 1.80]); ylim([168 184]);
ylabel('\omega_m (rad/s)'); title('Comparativo Dinâmico do IFOC (V_{dc} = 900 V)');
legend('Nominal', 'Dessintonizado (2\times R_r)', 'Compensado (ADALINE)', 'Location', 'southeast');

subplot(3,1,2); hold on; grid on; box on;
plot(D.Nominal.t_psi,        D.Nominal.psi,        'Color', c_nom,  'LineWidth', 1.2);
plot(D.Dessintonizado.t_psi, D.Dessintonizado.psi, 'Color', c_dess, 'LineWidth', 1.2, 'LineStyle', '--');
plot(D.Compensado.t_psi,     D.Compensado.psi,     'Color', c_comp, 'LineWidth', 1.2);
xlim([0.35 1.80]); ylim([0.80 1.45]);
ylabel('|\psi_r| (Wb)');

subplot(3,1,3); hold on; grid on; box on;
plot(D.Nominal.t_Te,        D.Nominal.Te,        'Color', c_nom,  'LineWidth', 0.8);
plot(D.Dessintonizado.t_Te, D.Dessintonizado.Te, 'Color', c_dess, 'LineWidth', 0.8);
plot(D.Compensado.t_Te,     D.Compensado.Te,     'Color', c_comp, 'LineWidth', 0.8);
xlim([0.35 1.80]); ylim([-2 26]);
ylabel('T_e (N\cdotm)'); xlabel('Tempo (s)');

exportgraphics(f1, 'fig1_comparativo_IFOC.pdf', 'ContentType', 'vector');
exportgraphics(f1, 'fig1_comparativo_IFOC.png', 'Resolution', 300);

% FIGURA 2: Convergencia Online do Observador (Partida a Quente - Degrau)
f2 = figure('Color', 'w', 'Units', 'centimeters', 'Position', [4 4 16 10]);
subplot(2,1,1); hold on; grid on; box on;
yline(Rr_quente, '--k', 'LineWidth', 1.2);
plot(D.Compensado.t_Rr, D.Compensado.Rr_hat, 'Color', c_roxo, 'LineWidth', 1.2);
xlim([0 1.80]); ylim([0.9 3.1]);
ylabel('R_r (\Omega)'); title('Convergência Online da Rede ADALINE (Partida a Quente)');
legend('R_{r,real} = 2,166 \Omega', 'R_{r,est} (ADALINE)', 'Location', 'southeast');

subplot(2,1,2); hold on; grid on; box on;
plot(D.Compensado.t_vm, D.Compensado.psi_vm, 'Color', c_nom,  'LineWidth', 1.2);
plot(D.Compensado.t_nm, D.Compensado.psi_nm, 'Color', c_dess, 'LineWidth', 1.2, 'LineStyle', '--');
xlim([0 1.80]); ylim([0 1.3]);
ylabel('|\psi_r| (Wb)'); xlabel('Tempo (s)');
legend('Modelo de Tensão |\psi_{vm}|', 'Modelo Neural |\psi_{nm}|', 'Location', 'southeast');

exportgraphics(f2, 'fig2_convergencia_Rr.pdf', 'ContentType', 'vector');
exportgraphics(f2, 'fig2_convergencia_Rr.png', 'Resolution', 300);

% FIGURA 3: Rastreamento Termico Continuo (3.0 s)
f3 = figure('Color', 'w', 'Units', 'centimeters', 'Position', [6 6 16 10]);
subplot(2,1,1); hold on; grid on; box on;
plot(D.Termico.t_Rrl, D.Termico.Rr_real, 'Color', c_dess, 'LineWidth', 1.5);
plot(D.Termico.t_Rrh, D.Termico.Rr_hat,  'Color', c_roxo, 'LineWidth', 1.1);
xlim([0 3.0]); ylim([1.0 2.35]);
ylabel('R_r (\Omega)'); title('Rastreamento Térmico Contínuo sob Impactos de Carga');
legend('R_{r,real}(t) (Exponencial LPTN)', 'R_{r,est}(t) (ADALINE)', 'Location', 'southeast');

subplot(2,1,2); hold on; grid on; box on;
plot(D.Termico.t_psi, D.Termico.psi, 'Color', c_comp, 'LineWidth', 1.2);
yline(psi_star_c2, '--k', 'LineWidth', 1.0);
xlim([0 3.0]); ylim([0.75 1.15]);
ylabel('|\psi_r| (Wb)'); xlabel('Tempo (s)');
legend('|\psi_r(t)| Compensado', '|\psi_r^*| Nominal', 'Location', 'southeast');

exportgraphics(f3, 'fig3_rastreamento_termico.pdf', 'ContentType', 'vector');
exportgraphics(f3, 'fig3_rastreamento_termico.png', 'Resolution', 300);

fprintf('\nFiguras exportadas com sucesso (PDF vetorial + PNG 300 dpi).\n');

%% --- Funcoes Auxiliares ---
function [t, y] = pegarSinalExato(runObj, nomeExato)
    for k = 1:runObj.SignalCount
        s = runObj.getSignalByIndex(k);
        if strcmp(strtrim(s.Name), nomeExato)
            t = s.Values.Time;
            y = squeeze(s.Values.Data);
            return;
        end
    end
    error('Sinal "%s" nao encontrado na run "%s".', nomeExato, runObj.Name);
end

function [imp, dVd_pct, Td] = calcImpactDrop(t, wm, t_step, t_fim, w_nom, tol_pct)
    w_pre   = mean(wm(t >= (t_step - 0.05) & t <= (t_step - 0.005)));
    idx_win = t >= t_step & t <= t_fim;
    t_w     = t(idx_win);
    w_w     = wm(idx_win);

    [w_min, i_min] = min(w_w);
    dVd_pct = (w_pre - w_min) / w_nom * 100;

    tol_rad = (tol_pct / 100) * w_nom;
    % Ultimo instante apos o vale em que a velocidade ainda esta abaixo da banda
    fora = find(w_w(i_min:end) < (w_pre - tol_rad));
    if isempty(fora)
        Td = t_w(i_min) - t_step;
    else
        Td = t_w(i_min + fora(end) - 1) - t_step;
    end
    imp = (dVd_pct * Td) / 2;
end

function imprimirLinha(rotulo, v_nom, v_des, v_com)
    var_pct = (v_com - v_des) / v_des * 100;
    fprintf('%-30s | %10.3f | %10.3f | %10.3f | %+9.1f%%\n', ...
        rotulo, v_nom, v_des, v_com, var_pct);
end