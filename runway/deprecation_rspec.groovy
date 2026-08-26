#!/usr/bin/env groovy
@Library('fs_jenkins_shared_library@v4.2')_
custom_stages = null
container_with_specs = null
pipeline {
  agent none
  options { 
    skipDefaultCheckout()
    timestamps()
    timeout(time: 120, unit: 'MINUTES')
    buildDiscarder(logRotator(numToKeepStr: '60', daysToKeepStr: '5', artifactNumToKeepStr: '10'))
  }
  parameters {
   string(name: 'BRANCH', defaultValue: 'tva_ruby_3_3_7', description: '')
   string(name: 'EMAIL_TO', defaultValue: env.RSPEC_DEFAULT_EMAIL_TO, description: '')
   booleanParam(name: 'ASSET_PRECOMPILE', defaultValue: false, description: 'Enable if public/assets changes in your branch')
   booleanParam(name: 'CONSOLE_LOG', defaultValue: true, description: 'Enable to debug the console output')
   booleanParam(name: 'SKIP_MOCK_FORMSERV', defaultValue: false, description: '')
  }
  stages {
    stage('Asset precompile') {
      when {
        beforeAgent true
        expression {
          params.ASSET_PRECOMPILE == true
        }
      }
      agent {
        kubernetes {
          inheritFrom 'itildesk-rspec-v3-4-2-arm'
          defaultContainer 'itildesk-rspec-v3-4-2-arm'
          label 'itildesk-rspec-v3-4-2-arm'
        }
      }
      options {
        retry(2)
      }
      steps {
        script {
          custom_stages = StagesListV3()
          custom_stages.asset_precompile()
        }
      }
    }
    stage('Get rakes') {
      agent {
        kubernetes {
            inheritFrom 'itildesk-rspec-v3-4-2-arm'
            defaultContainer 'itildesk-rspec-v3-4-2-arm'
            label 'itildesk-rspec-v3-4-2-arm'
        }
      }
      steps {
        script {
          sh """#!/bin/bash
            aws s3 cp s3://fservice-test/freshservicerunway_ssh_key ~/.ssh/id_rsa && chmod 400 ~/.ssh/id_rsa && ssh-keyscan github.com > /root/.ssh/known_hosts
            source /etc/profile.d/rvm.sh
            cd /home/jenkins/itildesk
            git checkout -- .
            git fetch origin $BRANCH
            git checkout $BRANCH
            cp spec/containers_with_specs.yml $WORKSPACE
          """
          container_with_specs = readYaml file: 'containers_with_specs.yml'
        }
      }
    }
    stage('Run rakes') {
      steps {
        script {
          def rakeNames = container_with_specs.keySet() as List
          def tasks = [:]
          rakeNames.each { def rakeName ->
            int parallel_count = 1
            if(container_with_specs[rakeName].containsKey('parallel_count')) {
              parallel_count = container_with_specs[rakeName]['parallel_count']
            }
            for(int i=0; i < parallel_count; i++) {
              Integer current_index = i
              tasks["${rakeName}-${parallel_count}-${current_index}"] = {
                retry(2) {
                  node('itildesk-rspec-v3-4-2-arm') {
                    container('itildesk-rspec-v3-4-2-arm') {
                      custom_stages = StagesListV3()
                      custom_stages.run_rspec("${rakeName}-${parallel_count}-${current_index}")    
                    }
                  }
                }
              }
            }
          }
          parallel tasks
        }
      }
    }
    stage('Merge logs') {
      agent {
        kubernetes {
            inheritFrom 'itildesk-rspec-v3-4-2-arm'
            defaultContainer 'itildesk-rspec-v3-4-2-arm'
            label 'itildesk-rspec-v3-4-2-arm'
        }
      }
      options {
        retry(2)
      }
      stages {
        stage('Find new errors') {
            steps {
                script {
                    custom_stages = StagesListV3()
                    custom_stages.findNewErrors()
                }
            }
        }
        stage('Merge coverage') {
            steps {
                script {
                    custom_stages.mergeRspecCoverage()
                }
            }
        }
        stage('Send report') {
            steps {
                script {
                custom_stages.sendReport()
                }
            }
        }
      }
    }
  }
}
