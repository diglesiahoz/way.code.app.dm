#!/bin/bash

# Examples:
# ./common.sh build
# ./common.sh build --all

if [ "$(basename "$(test -L "$0" && readlink "$0" || echo "$0")")" != "common.sh" ]
then
  echo  "Usage: $(dirname $(test -L "$0" && readlink "$0" || echo "$0"))/common.sh build [--all|--dry-run|--log|--force]"
  exit 1
else

  log "Building theme..."

  cmd "npm --prefix $APPSETTING_SERVICE_WWW_DRUPAL_WORKDIR/$APPSETTING_SERVICE_WWW_DRUPAL_FILE_SYSTEM_THEME_PATH install"
  checkError

  if [ "$APPSETTING_DEV" = "true" ]
  then
    cmd "npm --prefix $APPSETTING_SERVICE_WWW_DRUPAL_WORKDIR/$APPSETTING_SERVICE_WWW_DRUPAL_FILE_SYSTEM_THEME_PATH run build:dev"
    checkError
  else
    cmd "npm --prefix $APPSETTING_SERVICE_WWW_DRUPAL_WORKDIR/$APPSETTING_SERVICE_WWW_DRUPAL_FILE_SYSTEM_THEME_PATH run build:prod"
    checkError
  fi

  if [ "$2" = "--all" ]
  then
    log "Building storybook..."
    cmd "npm --prefix $APPSETTING_SERVICE_WWW_DRUPAL_WORKDIR/$APPSETTING_SERVICE_WWW_DRUPAL_FILE_SYSTEM_THEME_PATH run build-storybook"
    checkError

    # log "Building docs..."
    # cmd "npm --prefix $(dirname $APPSETTING_SERVICE_WWW_DRUPAL_WORKDIR)/.doc install"
    # checkError

    # cmd "npm --prefix $(dirname $APPSETTING_SERVICE_WWW_DRUPAL_WORKDIR)/.doc run build:doc"
    # checkError

    # cmd "npm --prefix $(dirname $APPSETTING_SERVICE_WWW_DRUPAL_WORKDIR)/.doc run build"
    # checkError
  fi

fi