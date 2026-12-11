*** Settings ***
Library    SSHLibrary

*** Variables ***
${HOST}    coolify.example.org

*** Keywords ***
Coolify answers through Traefik
    ${code} =    Execute Command    curl -k -s -o /dev/null -w '\%{http_code}' --max-time 30 --resolve ${HOST}:443:127.0.0.1 https://${HOST}/
    Should Match Regexp    ${code}    ^(2[0-9][0-9]|3[0-9][0-9]|401|403)$

Realtime server answers
    # Coolify 4.4+ runs Reverb in the coolify-app container, on port 6001
    ${rc} =    Execute Command    runagent -m ${module_id} podman exec coolify-app curl -fsS -o /dev/null http://127.0.0.1:6001/up
    ...    return_rc=True  return_stdout=False
    Should Be Equal As Integers    ${rc}  0

Podman socket is active
    ${output} =    Execute Command    runagent -m ${module_id} systemctl --user is-active podman.socket
    ...    return_rc=True
    Should Contain    ${output}    active

Coolify app has the podman socket
    ${rc} =    Execute Command    runagent -m ${module_id} podman exec coolify-app test -S /var/run/docker.sock
    ...    return_rc=True  return_stdout=False
    Should Be Equal As Integers    ${rc}  0

Coolify app has no podman socket
    ${rc} =    Execute Command    runagent -m ${module_id} podman exec coolify-app test -S /var/run/docker.sock
    ...    return_rc=True  return_stdout=False
    Should Not Be Equal As Integers    ${rc}  0

Database has its tables
    [Arguments]    ${module_id}
    ${output}  ${rc} =    Execute Command    runagent -m ${module_id} podman exec postgres-app psql -U coolify -d coolify -tAc "select count(*) from information_schema.tables where table_schema='public'"
    ...    return_rc=True
    Should Be Equal As Integers    ${rc}  0
    Should Not Be Equal As Integers    ${output.strip()}    0

*** Test Cases ***
Check if coolify is installed correctly
    ${output}  ${rc} =    Execute Command    add-module ${IMAGE_URL} 1
    ...    return_rc=True
    Should Be Equal As Integers    ${rc}  0
    &{output} =    Evaluate    ${output}
    Set Suite Variable    ${module_id}    ${output.module_id}

Check if coolify can be configured
    ${rc} =    Execute Command    api-cli run module/${module_id}/configure-module --data '{"host":"${HOST}","http2https":true,"lets_encrypt":false,"ssh_host_key_checking":"enforce"}'
    ...    return_rc=True  return_stdout=False
    Should Be Equal As Integers    ${rc}  0

Check if the configuration is read back
    ${output}  ${rc} =    Execute Command    api-cli run module/${module_id}/get-configuration
    ...    return_rc=True
    Should Be Equal As Integers    ${rc}  0
    &{config} =    Evaluate    json.loads('''${output}''')    modules=json
    Should Be Equal    ${config.host}    ${HOST}
    Should Be True    ${config.http2https}
    Should Not Be True    ${config.lets_encrypt}
    Should Be Equal    ${config.ssh_host_key_checking}    enforce

Check if the secrets are private
    ${output}  ${rc} =    Execute Command    runagent -m ${module_id} stat -c '\%a \%n' coolify-db.env database.env redis.env
    ...    return_rc=True
    Should Be Equal As Integers    ${rc}  0
    Should Be Equal    ${output}    600 coolify-db.env\n600 database.env\n600 redis.env
    ${output} =    Execute Command    runagent -m ${module_id} cat coolify.env
    Should Contain    ${output}    SSH_HOST_KEY_CHECKING=enforce
    Should Not Contain    ${output}    PASSWORD

Check if the resource profile and the prune can be configured
    ${rc} =    Execute Command    api-cli run module/${module_id}/configure-module --data '{"host":"${HOST}","http2https":true,"lets_encrypt":false,"ssh_host_key_checking":"enforce","resource_profile":"light","prune_enabled":true,"prune_retention_days":3}'
    ...    return_rc=True  return_stdout=False
    Should Be Equal As Integers    ${rc}  0
    ${rc} =    Execute Command    runagent -m ${module_id} grep -q '^PHP_FPM_PM_MAX_CHILDREN=10' coolify.env
    ...    return_rc=True  return_stdout=False
    Should Be Equal As Integers    ${rc}  0
    ${rc} =    Execute Command    runagent -m ${module_id} grep -q '^PHP_MEMORY_LIMIT=256M' coolify.env
    ...    return_rc=True  return_stdout=False
    Should Be Equal As Integers    ${rc}  0
    ${output} =    Execute Command    runagent -m ${module_id} systemctl --user is-active coolify-prune.timer
    ...    return_rc=True
    Should Contain    ${output}    active
    # Turning the prune off disables its timer
    ${rc} =    Execute Command    api-cli run module/${module_id}/configure-module --data '{"host":"${HOST}","http2https":true,"lets_encrypt":false,"ssh_host_key_checking":"enforce","prune_enabled":false,"allowed_ips":["127.0.0.1/32"],"additional_domains":["extra.${HOST}"]}'
    ...    return_rc=True  return_stdout=False
    Should Be Equal As Integers    ${rc}  0
    ${output}  ${rc} =    Execute Command    runagent -m ${module_id} systemctl --user is-enabled coolify-prune.timer
    ...    return_rc=True
    Should Not Be Equal As Integers    ${rc}  0
    ${output}  ${rc} =    Execute Command    api-cli run module/${module_id}/get-configuration
    ...    return_rc=True
    Should Be Equal As Integers    ${rc}  0
    &{config} =    Evaluate    json.loads('''${output}''')    modules=json
    Should Be Equal    ${config.resource_profile}    light
    Should Not Be True    ${config.prune_enabled}
    Should Be Equal As Integers    ${config.prune_retention_days}    3
    Should Contain    ${config.allowed_ips}    127.0.0.1/32
    Should Contain    ${config.additional_domains}    extra.${HOST}

Check if coolify works as expected
    Wait Until Keyword Succeeds    15 min    15 sec    Coolify answers through Traefik

Check if the realtime server works
    Wait Until Keyword Succeeds    5 min    10 sec    Realtime server answers
    ${output} =    Execute Command    runagent -m ${module_id} podman ps --format '{{.Names}}'
    Should Not Contain    ${output}    soketi-app

Check if the coolify app can be restarted
    ${rc} =    Execute Command    api-cli run module/${module_id}/restart-app
    ...    return_rc=True  return_stdout=False
    Should Be Equal As Integers    ${rc}  0
    Wait Until Keyword Succeeds    5 min    10 sec    Realtime server answers

Check if the NethServer backup saves the instance
    # The local WebDAV destination of the node
    ${output}  ${rc} =    Execute Command    api-cli run cluster/list-cluster-backup-endpoints
    ...    return_rc=True
    Should Be Equal As Integers    ${rc}  0
    ${url} =    Evaluate    json.loads($output)["endpoints"][0]["url"]    modules=json
    ${output}  ${rc} =    Execute Command    api-cli run cluster/add-backup-repository --data '{"name":"coolify-test","provider":"cluster","url":"${url}","password":"","parameters":{}}'
    ...    return_rc=True
    Should Be Equal As Integers    ${rc}  0
    ${repository} =    Evaluate    json.loads($output)["id"]    modules=json
    Set Suite Variable    ${repository}
    ${output}  ${rc} =    Execute Command    api-cli run cluster/add-backup --data '{"name":"coolify-test","repository":"${repository}","schedule":"daily","retention":1,"instances":["${module_id}"],"enabled":true}'
    ...    return_rc=True
    Should Be Equal As Integers    ${rc}  0
    ${backup_id} =    Evaluate    int($output)
    # module-backup runs module-dump-state, Restic, then module-cleanup-state
    ${rc} =    Execute Command    api-cli run cluster/run-backup --data '{"id":${backup_id}}'
    ...    return_rc=True  return_stdout=False
    Should Be Equal As Integers    ${rc}  0
    ${rc} =    Execute Command    runagent -m ${module_id} test -e dumps
    ...    return_rc=True  return_stdout=False
    Should Not Be Equal As Integers    ${rc}  0
    ${uuid}  ${rc} =    Execute Command    runagent -m ${module_id} printenv MODULE_UUID
    ...    return_rc=True
    Should Be Equal As Integers    ${rc}  0
    Set Suite Variable    ${backup_path}    coolify/${uuid.strip()}

Check if the instance restores from the backup
    ${output}  ${rc} =    Execute Command    api-cli run cluster/restore-module --data '{"repository":"${repository}","path":"${backup_path}","snapshot":"","node":1,"replace":true}'
    ...    return_rc=True
    Should Be Equal As Integers    ${rc}  0
    ${result} =    Evaluate    json.loads($output)    modules=json
    Should Not Be Equal    ${result}[module_id]    ${module_id}
    Set Suite Variable    ${module_id}    ${result}[module_id]

Check if the restored instance keeps its configuration
    ${output}  ${rc} =    Execute Command    api-cli run module/${module_id}/get-configuration
    ...    return_rc=True
    Should Be Equal As Integers    ${rc}  0
    &{config} =    Evaluate    json.loads('''${output}''')    modules=json
    Should Be Equal    ${config.host}    ${HOST}
    Should Be True    ${config.http2https}
    Should Not Be True    ${config.lets_encrypt}

Check if the restored instance keeps its data
    # The PostgreSQL dump was loaded: the Coolify schema is back
    Wait Until Keyword Succeeds    5 min    15 sec    Database has its tables    ${module_id}
    Wait Until Keyword Succeeds    15 min    15 sec    Coolify answers through Traefik

Check if local hosting can be enabled
    ${rc} =    Execute Command    api-cli run module/${module_id}/configure-module --data '{"host":"${HOST}","http2https":true,"lets_encrypt":false,"enable_local_hosting":true}'
    ...    return_rc=True  return_stdout=False
    Should Be Equal As Integers    ${rc}  0
    Podman socket is active
    Wait Until Keyword Succeeds    5 min    10 sec    Coolify app has the podman socket
    ${output}  ${rc} =    Execute Command    api-cli run module/${module_id}/get-configuration
    ...    return_rc=True
    Should Be Equal As Integers    ${rc}  0
    &{config} =    Evaluate    json.loads('''${output}''')    modules=json
    Should Not Be Equal As Integers    ${config.proxy_tcp_port}    0

Check if local hosting can be disabled
    ${rc} =    Execute Command    api-cli run module/${module_id}/configure-module --data '{"host":"${HOST}","http2https":true,"lets_encrypt":false,"enable_local_hosting":false}'
    ...    return_rc=True  return_stdout=False
    Should Be Equal As Integers    ${rc}  0
    Wait Until Keyword Succeeds    5 min    10 sec    Coolify app has no podman socket

Check if a second instance is isolated
    ${output}  ${rc} =    Execute Command    add-module ${IMAGE_URL} 1
    ...    return_rc=True
    Should Be Equal As Integers    ${rc}  0
    &{second} =    Evaluate    ${output}
    Set Suite Variable    ${second_id}    ${second.module_id}
    ${rc} =    Execute Command    api-cli run module/${second_id}/configure-module --data '{"host":"second.${HOST}","http2https":true,"lets_encrypt":false}'
    ...    return_rc=True  return_stdout=False
    Should Be Equal As Integers    ${rc}  0
    # Each instance gets its own NS8 TCP ports
    ${ports1} =    Execute Command    runagent -m ${module_id} grep -E '^(CLIENT|SOCKET|WEBSOCKET|PROXY)_TCP_PORT=' environment | sort
    ${ports2} =    Execute Command    runagent -m ${second_id} grep -E '^(CLIENT|SOCKET|WEBSOCKET|PROXY)_TCP_PORT=' environment | sort
    Should Not Be Equal    ${ports1}    ${ports2}
    ${rc} =    Execute Command    remove-module --no-preserve ${second_id}
    ...    return_rc=True  return_stdout=False
    Should Be Equal As Integers    ${rc}  0

Check if coolify is removed correctly
    ${rc} =    Execute Command    remove-module --no-preserve ${module_id}
    ...    return_rc=True  return_stdout=False
    Should Be Equal As Integers    ${rc}  0
