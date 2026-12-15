# Input is docker inspect JSON. Check membership and every replica separately.
def service: .Config.Labels["com.docker.compose.service"];
($expected | length > 0) and
(map(service) | unique) == ($expected | keys) and
all(.[];
  if $expected[service] == "no" then
    .State.Status == "exited" and .State.ExitCode == 0
  else
    .State.Status == "running" and (.State.Health == null or .State.Health.Status == "healthy") and .RestartCount == 0
  end)
