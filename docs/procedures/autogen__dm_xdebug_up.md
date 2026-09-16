# dm.xdebug.up

📂 `app/custom/app/dm/config/proc/xdebug.up.yml`


### Código
```yml
example:
  - '(({}.tmp.proc.sig))'
task:
  require:
    config:
      - .*(\.local) origin
  do:
    - event: origin startup
    - call: exec
      args:
        cmd: >-
          docker exec (({}.var.docker_exec_tty))
          (({origin}.appsetting.service.www.host)) sudo phpenmod -s fpm xdebug
        out: true
    - call: exec
      args:
        cmd: >-
          docker exec (({}.var.docker_exec_tty))
          (({origin}.appsetting.service.www.host)) sudo phpenmod -s cli xdebug
        out: true
    - call: exec
      args:
        cmd: >-
          docker exec (({}.var.docker_exec_tty))
          (({origin}.appsetting.service.www.host)) sudo service
          php(({origin}.appsetting.service.www.php.release))-fpm reload
        out: false
    - call: exec
      args:
        cmd: >-
          docker exec (({}.var.docker_exec_tty))
          (({origin}.appsetting.service.www.host)) sudo service
          php(({origin}.appsetting.service.www.php.release))-cli reload
        out: false
    - call: log
      args:
        message: Done!
        type: success
    - event: origin windup
```