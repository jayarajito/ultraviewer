# Refreshes the `ecr-pull` image pull secret (ECR tokens expire after 12h) and restarts the
# jkr-server pod so it can pull its image again. Same steps as the deploy workflows.
#   powershell -NoProfile -File scripts\refresh-ecr-pull-secret.ps1 -Namespace jkr-int
param(
    [ValidateSet('jkr-int', 'jkr-prod')] [string]$Namespace = 'jkr-int',
    [string]$Region = 'us-east-1',
    [string]$Registry = '408402094561.dkr.ecr.us-east-1.amazonaws.com',
    [string]$Context = 'kubernetes-admin@kubernetes'
)
$ErrorActionPreference = 'Stop'
$token = aws ecr get-login-password --region $Region
if ($LASTEXITCODE -ne 0 -or -not $token) { throw 'aws ecr get-login-password failed' }
$yaml = kubectl --context $Context create secret docker-registry ecr-pull --namespace $Namespace `
    --docker-server=$Registry --docker-username=AWS --docker-password=$token --dry-run=client -o yaml
$yaml | kubectl --context $Context apply -f -
if ($LASTEXITCODE -ne 0) { throw 'kubectl apply of ecr-pull failed' }
kubectl --context $Context -n $Namespace rollout restart deploy/jkr-server
kubectl --context $Context -n $Namespace rollout status deploy/jkr-server --timeout=180s
kubectl --context $Context -n $Namespace get pods -o wide
