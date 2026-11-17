# dm.make.drupal.install

📂 `app/custom/app/dm/config/proc/make.drupal.install.yml`


### Código
```yml
help: Instala sitio Drupal
example:
  - '(({}.tmp.proc.sig)) basic'
  - '(({}.tmp.proc.sig)) advanced'
  - '(({}.tmp.proc.sig)) basic -fyv'
  - '(({}.tmp.proc.sig)) advanced -fyv'
task:
  require:
    config:
      - .*(\.local) origin
    args:
      profile:
        type: String
        required: true
        default:
          - basic
          - advanced
        help: Paquete de instalación definido en el perfil (hook install.profiles)
    opt: {}
    settings:
      appsetting.stack: ^drupal
  do:
    - event: origin startup
    - check:
        data:
          - key: '(({}.var.install.profiles))'
            is: Object
        'false':
          - call: exit
            args:
              data: >-
                Origin profile must declare install.profiles (object) in
                dm.make.drupal[.install] startup
    - call: var
      args:
        key: composer.run
        value: false
    - call: var
      args:
        key: drush.run
        value: false
    - call: var
      args:
        key: cim.partial
        value: false
    - check:
        data:
          - key: '(({}.args.profile))'
            is: equal
            value: basic
        'true':
          - call: var
            args:
              key: composer.run
              value: '(({}.var.install.profiles.basic.composer_run))'
          - call: var
            args:
              key: drush.run
              value: '(({}.var.install.profiles.basic.drush_run))'
          - call: var
            args:
              key: cim.partial
              value: '(({}.var.install.profiles.basic.cim_partial))'
    - check:
        data:
          - key: '(({}.args.profile))'
            is: equal
            value: advanced
        'true':
          - call: var
            args:
              key: composer.run
              value: '(({}.var.install.profiles.advanced.composer_run))'
          - call: var
            args:
              key: drush.run
              value: '(({}.var.install.profiles.advanced.drush_run))'
          - call: var
            args:
              key: cim.partial
              value: '(({}.var.install.profiles.advanced.cim_partial))'
    - check:
        data:
          - key: '(({}.var.composer.run))'
            is: Array
        'true':
          - call: log
            args:
              message: 'Install profile: (({}.args.profile))'
              type: label
        'false':
          - call: exit
            args:
              data: >-
                Install profile "(({}.args.profile))" not found in origin
                install.profiles
    - label: Apagando servicios
      call: exec
      args:
        cmd: '(({}.exec)) (({origin}._config_name)) dm.down (({}.optSig))'
        out: true
    - call: var
      args:
        key: deploy_all_stack
        value: true
    - check:
        data:
          - key: '(({}.opt.f))'
            is: true
        'true':
          - call: exec
            args:
              cmd: '(({}.exec)) (({origin}._config_name)) dm.down 2>/dev/null'
              out: false
          - call: exec
            args:
              cmd: 'docker volume rm "(({origin}._tag))-db_data" 2>/dev/null'
              out: false
          - label: Desplegando configuración
            call: dm.init
            args:
              remove_all: true
              name: '(({origin}.appsetting.stack))'
              include: []
        'false':
          - label: Desplegando configuración
            call: dm.init
            args:
              remove_all: false
              name: '(({origin}.appsetting.stack))'
              include: []
    - label: Levantando servicios
      call: exec
      args:
        cmd: '(({}.exec)) (({origin}._config_name)) dm.up (({}.optSig))'
        out: true
    - call: ask
      args:
        message: ¿Deseas instalar Drupal? (Sobreescribe datos)
        exitIfNegative: true
    - label: Creando proyecto Drupal
      call: exec
      args:
        cd: '(({origin}._root))'
        cmd: >-
          (({}.exec)) dm.composer create
          "drupal/recommended-project:(({origin}.appsetting.service.www.drupal.release))"
    - label: Establece ruta de ficheros
      call: exec
      args:
        cd: '(({origin}._root))'
        cmd: >-
          mkdir -p app/drupal && cp -r app/drupal/recommended-project/.
          app/drupal/ && rm -r app/drupal/recommended-project
    - check:
        data:
          - key: '(({}.var.composer.run))'
            is: Array
        'true':
          - loop: '(({}.var.composer.run))'
            do:
              - label: Ejecutando "(())"
                call: exec
                args:
                  cd: '(({origin}._root))'
                  cmd: '(({}.exec)) dm.composer -n (())'
    - label: Actualiza
      call: exec
      args:
        cd: '(({origin}._root))'
        cmd: '(({}.exec)) dm.composer install'
    - label: Vaciando tablas de base de datos
      call: exec
      args:
        cd: '(({origin}._root))'
        cmd: '(({}.exec)) dm.drush sql-drop -y'
    - call: var
      args:
        key: password
        value: admin
    - label: Instalando Drupal
      call: exec
      args:
        cd: '(({origin}._root))'
        cmd: >-
          (({}.exec)) dm.drush site:install -y --site-name=(({origin}._name))
          --account-name=admin --account-pass=(({}.var.password))
    - check:
        data:
          - key: '(({}.var.drush.run))'
            is: Array
        'true':
          - loop: '(({}.var.drush.run))'
            do:
              - label: Ejecutando "(())"
                call: exec
                args:
                  cd: '(({origin}._root))'
                  cmd: '(({}.exec)) dm.drush -y (())'
    - check:
        data:
          - key: '(({}.var.cim.partial))'
            is: true
        'true':
          - label: Importando configuración
            call: exec
            args:
              cd: '(({origin}._root))'
              cmd: >-
                (({}.exec)) dm.drush cim --partial
                --source=(({origin}.appsetting.service.www.target))/app/drupal/config
                -y
    - label: Exportando configuración
      call: exec
      args:
        cd: '(({origin}._root))'
        cmd: '(({}.exec)) dm.drush cex -y'
    - label: Estableciendo propietario y permisos
      call: exec
      args:
        cmd: 'sudo chown -R $(id -u):www-data (({origin}._root))/app/drupal'
    - label: Ejecutando cron
      call: exec
      args:
        cd: '(({origin}._root))'
        cmd: '(({}.exec)) dm.drush cron'
        out: true
    - label: Estableciendo propietario y permisos
      call: exec
      args:
        cmd: >-
          sudo chmod -R g+w
          (({origin}._root))/app/drupal/web/sites/default/files
    - label: Estableciendo propietario y permisos
      call: exec
      args:
        cmd: >-
          sudo chmod -R g+w
          (({origin}._root))/app/drupal/web/sites/default/private
    - event: origin windup
```