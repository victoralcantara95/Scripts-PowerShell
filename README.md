🛠️ Windows Preventive Maintenance (PowerShell)

Script em PowerShell desenvolvido para padronizar e agilizar rotinas de manutenção preventiva, diagnóstico de hardware/sistema e higienização segura em estações de trabalho Windows.

O foco do projeto é oferecer uma ferramenta leve, transparente e auditável para suporte técnico e administração de sistemas, consolidando verificações essenciais e gerando um resumo final com alertas acionáveis.

📋 O que o script executa

Validação de privilégios: garante a execução como Administrador antes de iniciar qualquer rotina.

Auditoria automática (Start-Transcript): registra toda a saída do terminal em arquivo .txt com data e hora na pasta Documentos (compatível com redirecionamento do OneDrive).

Inventário básico: coleta usuário logado, hostname, modelo do equipamento, número de série (BIOS), processador, memória RAM total e status da bateria (em notebooks).

Saúde do sistema e hardware:

Tempo de atividade (uptime).

Espaço livre na unidade C:.

Integridade física dos discos via S.M.A.R.T. (Get-PhysicalDisk).

Verificação de reinicialização pendente (chaves de registro CBS e Windows Update).

Conectividade real: identifica o IPv4 do adaptador de rede ativo e testa a resolução de nomes via DNS.

Higienização e serviços: limpa pastas temporárias (Windows\Temp e LocalAppData\Temp), esvazia a Lixeira, executa o flush do cache DNS e reinicia o serviço de Spooler de impressão (quando habilitado).

Análise de gargalos: exibe os 3 processos com maior consumo de memória RAM.

Resumo Final Acionável: destaca em vermelho apenas os pontos críticos que exigem intervenção (uptime ≥ 7 dias, menos de 20 GB livres em C:, falha S.M.A.R.T., erro de DNS ou reboot pendente).

🧠 Decisões Técnicas

Get-CimInstance no lugar de Get-WmiObject: utilização dos cmdlets modernos recomendados pela Microsoft, garantindo melhor desempenho e compatibilidade com versões atuais do PowerShell.

Preservação da pasta Prefetch: a pasta C:\Windows\Prefetch não é limpa propositalmente. Além de auxiliar o Windows no carregamento mais rápido de aplicativos, sob a ótica de Segurança da Informação (DFIR/Blue Team) o Prefetch é um artefato forense valioso para comprovar histórico de execução de binários.

Teste DNS sem depender de ICMP: uso de Resolve-DnsName -DnsOnly em vez de Test-NetConnection, evitando falsos negativos em redes corporativas onde o protocolo ICMP (ping) é bloqueado por firewall.

Caminho dinâmico para logs: uso de [Environment]::GetFolderPath('MyDocuments') com fallback para $env:TEMP, evitando falhas quando a pasta Documentos é redirecionada para o OneDrive.

⚙️ Pré-requisitos

Windows 10 ou Windows 11.

PowerShell 5.1 ou superior.

Privilégios de Administrador.

🚀 Como Executar

Clone o repositório ou baixe o arquivo .ps1:

git clone https://github.com/VictorFlay/windows-preventive-maintenance-ps.git
cd windows-preventive-maintenance-ps


Abra o PowerShell como Administrador.

Execute o script (utilizando -ExecutionPolicy Bypass apenas para a sessão atual, caso a política local restrinja scripts não assinados):

powershell -ExecutionPolicy Bypass -File .\Manutencao_Estacao_Preventiva.ps1


Ao finalizar, o relatório completo estará salvo na sua pasta Documentos com o padrão:

Manutencao_Preventiva_Log_AAAAMMDD_HHMMSS.txt


🖼️ Exemplo de Execução

(Espaço reservado para print da execução do script no terminal exibindo o inventário e o bloco de Resumo Final)

<img width="2817" height="1944" alt="image" src="https://github.com/user-attachments/assets/ecfc52e4-d273-4c84-88ee-5cbad3668e3c" />



🗺️ Próximos Passos (Roadmap)

[ ] Opção de exportação do diagnóstico em formato JSON ou CSV.

[ ] Parâmetro -SkipCleanup para rodar apenas em modo de diagnóstico/auditoria.

[ ] Verificação adicional de status do Windows Defender e Firewall.

👤 Autor

Desenvolvido por Victor Alcantara

🔗 LinkedIn | 💻 GitHub
