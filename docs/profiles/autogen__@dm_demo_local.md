# @dm.demo.local

📂 `app/custom/app/dm/config/@/demo/demo.local.yml`


### Código
```yml
appsetting:
  stack: drupal-11
  wildcard_host:
    - demo.es
  path:
    backup_db: ((_root))/private/db
  service:
    db:
      leap_from: {}
      base_image: 'mariadb:11'
      extra_commands: []
      name: ((_tag))
      user: ((_tag))_user
      pass: ((_tag))_pass
      conf:
        db-export:
          excluded-tables: []
    doc:
      base_image: 'node:20-alpine'
      extra_commands: []
    pma:
      base_image: phpmyadmin/phpmyadmin
      extra_commands: []
    mailpit:
      base_image: 'axllent/mailpit:latest'
      extra_commands: []
    playwright:
      base_image: 'mcr.microsoft.com/playwright:v1.52.0-noble'
      extra_commands: []
    redis:
      base_image: 'redis:7.2-alpine'
      extra_commands: []
    solr:
      base_image: solr
      extra_commands: []
    www:
      base_image: 'ubuntu:24.04'
      target: /opt/((_tag))
      extra_commands: []
      webserver: nginx
      ngrok:
        token: 2zEGqBrUcTkkwdQwb5O6JBsH5vm_2bHgGM4nEFZo8SeFnJVNp
      php:
        release: 8.5
      composer:
        release: 2
      drupal:
        release: ^11
        workdir: ((appsetting.service.www.target))/drupal
        error_level: verbose
        file_system:
          config_path: ../config
          public_path: sites/default/files
          private_path: sites/default/private
          temp_path: /tmp
          theme_path: web/themes/custom/puzz
      curl: 'http://((_tag))-www'
env:
  - APPSETTING_DEV=true
tags:
  files: >-
    ((_root))/drupal/web/((appsetting.service.www.drupal.file_system.public_path))/
hook:
  args: {}
  call:
    dm.trace:
      dm.makeTrace:
        to_track:
          access:
            type: tail
            trace: /var/log/nginx/access.log
          error:
            type: tail
            trace: /var/log/nginx/error.log
          drupal.log:
            type: drush
            trace: 'watchdog:tail --extended'
          drupal.error:
            type: drush
            trace: 'watchdog:tail --severity-min=3 --extended'
  event:
    dm.init:
      startup:
        - call: var
          args:
            key: deploy_all_stack
            value: false
        - call: var
          args:
            key: deploy_exclude_stack
            value:
              - ^next(/|$)
              - ^private/sh/_headless_setup\.sh$
              - ^drupal/web/modules/custom/dm_oauth_password(/|$)
              - ^drupal/web/modules/custom/dm_content_access(/|$)
              - ^drupal/web/sites/default/services\.headless\.local\.yml$
      windup: {}
    dm.db.import:
      startup:
        - call: exec
          args:
            cmd: '(({}.exec)) ((_config_name)) db.clean -y'
            out: true
      windup:
        - call: exec
          args:
            cd: ((_root))
            cmd: '(({}.exec)) drush cr'
            out: true
    dm.db.sync:
      before_db_import:
        - call: exec
          args:
            cmd: '(({}.exec)) ((_config_name)) db.clean -y'
            out: true
      windup:
        - call: exec
          args:
            cd: ((_root))
            cmd: '(({}.exec)) drush cr'
            out: true
    dm.up:
      startup: {}
      windup: {}
    dm.make.drupal.reinstall:
      startup: {}
      windup:
        - call: exec
          args:
            cmd: '(({}.exec)) ((_config_name)) dm.drush uli'
            out: true
        - call: exec
          args:
            cmd: >-
              (({}.exec)) ((_config_name)) dm.drush cset system.site page.front
              /node/1 -y
            out: true
    dm.make.drupal.install:
      startup:
        - call: var
          args:
            key: deploy_exclude_stack
            value:
              - ^next(/|$)
              - ^private/sh/_headless_setup\.sh$
              - ^drupal/web/modules/custom/dm_oauth_password(/|$)
              - ^drupal/web/modules/custom/dm_content_access(/|$)
              - ^drupal/web/sites/default/services\.headless\.local\.yml$
        - call: var
          args:
            key: install.profiles
            value:
              basic:
                composer_run:
                  - require drush/drush
                drush_run: false
                cim_partial: false
              advanced:
                composer_run:
                  - require drush/drush
                  - require drupal/redis
                  - require drupal/symfony_mailer_lite
                  - require drupal/admin_toolbar
                  - require drupal/ckeditor5_plugin_pack
                  - require drupal/copyright_block
                  - require drupal/devel
                  - require drupal/dotenv
                  - require drupal/easy_email
                  - require drupal/eca
                  - require drupal/environment_indicator
                  - require drupal/image_widget_crop
                  - require drupal/link_attributes
                  - 'require drupal/masquerade:^2.0@RC'
                  - require drupal/menu_link_attributes
                  - require drupal/metatag
                  - require drupal/modeler
                  - require drupal/paragraphs
                  - require drupal/pathauto
                  - require drupal/redirect
                  - require drupal/search_api_solr
                  - require drupal/symfony_mailer_lite
                  - require drupal/twig_tweak
                  - 'require drupal/ultimate_cron:^2.0@beta'
                  - 'require drupal/viewsreference:^2.0@beta'
                  - 'require drupal/webform:^6.3@beta'
                drush_run:
                  - 'pm:enable redis'
                  - 'pm:enable symfony_mailer_lite'
                  - 'pm:enable admin_toolbar'
                  - 'pm:enable admin_toolbar_tools'
                  - 'pm:enable ckeditor5_plugin_pack'
                  - 'pm:enable copyright_block'
                  - 'pm:enable devel'
                  - 'pm:enable easy_email'
                  - 'pm:enable eca'
                  - 'pm:enable environment_indicator'
                  - 'pm:enable link_attributes'
                  - 'pm:enable locale'
                  - 'pm:enable masquerade'
                  - 'pm:enable media_library'
                  - 'pm:enable menu_link_attributes'
                  - 'pm:enable metatag'
                  - 'pm:enable modeler'
                  - 'pm:enable paragraphs'
                  - 'pm:enable pathauto'
                  - 'pm:enable redirect'
                  - 'pm:enable responsive_image'
                  - 'pm:enable search_api_solr'
                  - 'pm:enable twig_tweak'
                  - 'pm:enable ultimate_cron'
                  - 'pm:enable viewsreference'
                  - 'pm:enable webform'
                  - 'pm:enable webform_ui'
                  - cset system.performance css.preprocess 1
                  - cset system.performance js.preprocess 1
                  - cset locale.settings translation.import_enabled false
                  - cset symfony_mailer_lite.settings default_transport smtp
                  - cset automated_cron.settings interval 0
                  - 'user:create admin.editor --password admin'
                  - 'user:role:add content_editor admin.editor'
                cim_partial: true
      windup:
        - call: exec
          args:
            cmd: '(({}.exec)) ((_config_name)) run build.doc'
            out: true
        - call: exec
          args:
            cmd: '(({}.exec)) ((_config_name)) dm.drush uli'
            out: true
        - label: Estableciendo proyecto Git
          call: exec
          args:
            cd: ((_root))
            cmd: >-
              git init 2>/dev/null && git checkout -b develop && git add . &&
              git config user.name 'dummy' && git config user.email
              'dummy@dummy.org' && git commit -m "Initial commit" && git config
              --unset user.name && git config --unset user.email
            out: false
    dm.run:
      fix.perm:
        - call: exec
          args:
            cmd: >-
              (({}.exec)) ((_config_name)) dm.exec
              "((appsetting.service.www.target))/private/sh/common.sh fix_perm
              (({}.optAll))"
            out: true
      scan:
        - call: exec
          args:
            cmd: '(({}.exec)) ((_config_name)) sonar.scan -v'
            out: true
      test:
        - call: exec
          args:
            cmd: >-
              docker exec (({}.var.docker_exec_tty)) ((_key))-playwright npx
              playwright test
            out: true
      build.doc:
        - call: exec
          args:
            cmd: >-
              (({}.exec)) ((_config_name)) dm.exec "npm --prefix
              ((appsetting.service.www.target))/.doc install"
            out: true
        - call: exec
          args:
            cmd: >-
              (({}.exec)) ((_config_name)) dm.exec "npm --prefix
              ((appsetting.service.www.target))/.doc run clear"
            out: true
        - call: exec
          args:
            cmd: >-
              (({}.exec)) ((_config_name)) dm.exec "npm --prefix
              ((appsetting.service.www.target))/.doc run build:doc"
            out: true
        - call: exec
          args:
            cmd: >-
              (({}.exec)) ((_config_name)) dm.exec "npm --prefix
              ((appsetting.service.www.target))/.doc run build"
            out: true
      startkit:
        - call: exec
          args:
            cmd: >-
              (({}.exec)) ((_config_name)) composer config
              repositories.aws_cloudwatch git
              https://gitlab.opentrends.net/memora/package/drupal/aws-cloudwatch.git
            out: true
        - call: exec
          args:
            cmd: >-
              (({}.exec)) ((_config_name)) composer config
              repositories.entity_sync git
              https://gitlab.opentrends.net/memora/package/drupal/entity-sync.git
            out: true
        - call: exec
          args:
            cmd: >-
              (({}.exec)) ((_config_name)) composer config
              repositories.puzz_core git
              https://gitlab.opentrends.net/memora/package/drupal/puzz-core.git
            out: true
        - call: exec
          args:
            cmd: >-
              (({}.exec)) ((_config_name)) composer require
              diglesiahoz/aws_cloudwatch
            out: true
        - call: exec
          args:
            cmd: >-
              (({}.exec)) ((_config_name)) composer require
              diglesiahoz/entity_sync
            out: true
        - call: exec
          args:
            cmd: >-
              (({}.exec)) ((_config_name)) composer require
              diglesiahoz/puzz_core
            out: true
        - call: exec
          args:
            cmd: '(({}.exec)) ((_config_name)) drush en entity_sync -y'
            out: true
```