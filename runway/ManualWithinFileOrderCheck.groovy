#!/usr/bin/env groovy
@Library('fs_jenkins_shared_library@v4.3.11')_

pipeline {
  agent none
  options {
    skipDefaultCheckout()
    timestamps()
    timeout(time: 300, unit: 'MINUTES') // Increased timeout in case ALL_SPECS is used
    buildDiscarder(logRotator(numToKeepStr: '60', daysToKeepStr: '5', artifactNumToKeepStr: '10'))
  }
  environment {
    GEM_CONTRIBSYS_KEY = credentials('GEM_CONTRIBSYS_KEY')
  }
  parameters {
    string(name: 'BRANCH', defaultValue: 'prestaging', description: 'Branch to run tests against')
    string(name: 'OPTIONAL_LABEL', defaultValue: '', description: 'Optional label for the run')
    choice(name: 'EXECUTION_MODE', choices: ['CHANGED_FILES_ONLY', 'MANUAL_LIST', 'ALL_SPECS'], description: 'Which specs to run')
    string(name: 'CHANGE_TARGET', defaultValue: 'prestaging', description: 'Base branch for diff when using CHANGED_FILES_ONLY mode')
    choice(name: 'RANDOM_RUNS', choices: ['5', '3', '4', '6', '7'], description: 'Number of random runs per spec')
    text(name: 'FILES', defaultValue: '', description: 'List of files to check (used in MANUAL_LIST mode). WARNING: Do not paste thousands of files here, it will crash the build with "Argument list too long".')
    string(name: 'MAX_NODES', defaultValue: '20', description: 'Maximum number of parallel nodes to use')
  }
  stages {
    stage('Initialize') {
      steps {
        script {
          currentBuild.description = "<a href='https://github.com/freshdesk/itildesk/tree/${params.BRANCH}' target='_blank'>${params.BRANCH}</a><br>"
          if (params.OPTIONAL_LABEL) {
            currentBuild.description += "Label: ${params.OPTIONAL_LABEL}<br>"
          }
        }
      }
    }
    stage('Checkout & Prepare') {
      agent {
        kubernetes {
          inheritFrom 'itildesk-rspec-v3-4-2-arm'
          defaultContainer 'itildesk-rspec-v3-4-2-arm'
          label 'itildesk-rspec-v3-4-2-arm'
        }
      }
      steps {
        script {
          cleanWs()
          sh """#!/bin/bash
            aws s3 cp s3://fservice-test/freshservicerunway_ssh_key ~/.ssh/id_rsa && chmod 400 ~/.ssh/id_rsa && ssh-keyscan github.com > /root/.ssh/known_hosts
            source /etc/profile.d/rvm.sh
            cd /home/jenkins/itildesk
            git checkout -q -- .
            git fetch -q origin ${params.BRANCH}
            git checkout -q ${params.BRANCH}
          """
          
          // Download execution time report from S3
          sh """#!/bin/bash
            aws s3 cp s3://fservice-test/repository/itildesk/execution_time_report_prestaging.json \${WORKSPACE}/s3_execution_time_report.json || true
          """
          
          if (fileExists('s3_execution_time_report.json')) {
            stash name: 's3_execution_time_report', includes: 's3_execution_time_report.json'
          }
          
          def specFilesList = []
          if (params.EXECUTION_MODE == 'ALL_SPECS') {
            def allSpecsStr = sh(returnStdout: true, script: "cd /home/jenkins/itildesk && find spec components unit -type f -name '*_spec.rb' || true").trim()
            specFilesList = allSpecsStr.split('\n').toList().findAll { it.trim() }
          } else if (params.EXECUTION_MODE == 'CHANGED_FILES_ONLY') {
            def diffOut = sh(returnStdout: true, script: """#!/bin/bash
              cd /home/jenkins/itildesk
              git fetch -q origin ${params.CHANGE_TARGET}
              git diff --name-status origin/${params.CHANGE_TARGET}...HEAD | awk '\$1 ~ /^D/ {next} {print \$NF}' | sort -u
            """).trim()
            def paths = diffOut ? (diffOut.split("\\n") as List) : []
            def specRegex = ~/^(spec\\/.*_spec\\.rb|components\\/[^\\/]+\\/spec\\/.*_spec\\.rb|components\\/[^\\/]+\\/integration_spec\\/.*_spec\\.rb|unit\\/.*_spec\\.rb|components\\/[^\\/]+\\/unit\\/.*_spec\\.rb|spec\\/api\\/unit\\/.*_spec\\.rb)\$/
            specFilesList = paths.collect { it.toString().trim().replaceFirst(/^\\.\\/+/, "") }.findAll { it && (it ==~ specRegex) }.unique()
          } else if (params.EXECUTION_MODE == 'MANUAL_LIST') {
            if (params.FILES?.trim()) {
              specFilesList = params.FILES.split('\\s+').toList().findAll { it.trim() && fileExists(it) }
            }
          }
          
          if (specFilesList.isEmpty()) {
            error("No spec files provided or found for mode ${params.EXECUTION_MODE}.")
          }
          
          echo "Found ${specFilesList.size()} spec files to process."
          
          // Stash the list of files so we can use it in the next stage
          writeJSON file: 'files_to_check.json', json: specFilesList
          stash name: 'files_to_check', includes: 'files_to_check.json'
        }
      }
    }
    stage('Within-file Order Dependency Check') {
      agent {
        kubernetes {
          inheritFrom 'itildesk-rspec-v3-4-2-arm'
          defaultContainer 'itildesk-rspec-v3-4-2-arm'
          label 'itildesk-rspec-v3-4-2-arm'
        }
      }
      steps {
        script {
          unstash 'files_to_check'
          def filesToCheck = readJSON file: 'files_to_check.json'
          
          catchError(buildResult: 'SUCCESS', stageResult: 'SUCCESS') {
            WithinFileOrderCheck(
              branch: params.BRANCH.toString(),
              specFiles: filesToCheck,
              maxNodes: params.MAX_NODES,
              randomRuns: params.RANDOM_RUNS,
              title: "Within-file Order Dependency Check ${params.OPTIONAL_LABEL ? '(' + params.OPTIONAL_LABEL + ')' : ''}",
              reportDir: 'ordercheck_reports',
              stashName: 'within_file_ordercheck',
              meta: [
                'Label': params.OPTIONAL_LABEL,
                'Mode': params.EXECUTION_MODE,
                'Random Runs': params.RANDOM_RUNS,
                'Total files': filesToCheck.size()
              ]
            )
          }
        }
      }
    }
  }
}