#!/usr/bin/env groovy
@Library('fs_jenkins_shared_library@v4.3.13')_
import java.util.regex.Pattern
ghprbCommentBody = isTriggerByComment()
is_all_task_completed = null
github = null
latestCommitId = null
custom_stages = null
start_rspec = null
onlyFrontendChanges = false
FRONTEND_ONLY_PREFIXES = ["frontend/", "public/"]
FRONTEND_ONLY_FILES = ["config/locales/alpha.yml", "config/locales/en.yml"]
MAX_PREDICTED_SPEC_COUNT = 1000
assetPrecompile = false
isTriggerByEvent = false
container_with_specs = null
container_spec_map = null
// List of container names that should be randomized, loaded from randomized_containers.yml
// This provides centralized control over which test containers use random execution order
randomized_containers_list = []
fullRspecDuration = null
predictedRspecDuration = null
logAccuracy = false
isTriggerByGithubActions = false
syntaxErrorCheck = false
isDuplicateSpecs = false
rspecRunType = null
pipeline {
  agent none

  options {
    skipDefaultCheckout()
    timestamps()
    timeout(time: 180, unit: 'MINUTES')
    buildDiscarder(logRotator(numToKeepStr: '15', daysToKeepStr: '5', artifactNumToKeepStr: '1'))
    disableConcurrentBuilds abortPrevious: true
    // copyArtifactPermission("/FRESHSERVICE/ITILDESK_RSPEC/PR-${CHANGE_ID}")
  }
  environment {
    GITHUB_PERSONAL_TOKEN = get_credentials(['github-personal-token','github-personal-token1'])
    FRESHRELEASE_TOKEN = credentials('freshrelease_api_token')
    GEM_CONTRIBSYS_KEY = credentials('GEM_CONTRIBSYS_KEY')
    REPO_URL = 'https://api.github.com/repos/freshdesk/itildesk/'
    EFFECTIVE_RSPEC_POD_TEMPLATE = 'itildesk-rspec-v3-4-2-arm'
  }
  parameters {
    string(name: 'RSPEC_RUN_TYPE', defaultValue: 'default', description: '')
    booleanParam(name: 'CONSOLE_LOG', defaultValue: false, description: 'Enable verbose console output for debugging')
    booleanParam(name: 'ENABLE_RERUN', defaultValue: true, description: 'Enable to automatically rerun failed specs')
    booleanParam(name: 'ENABLE_RANDOMISATION_FOR_SAFE_CONTAINERS', defaultValue: true, description: 'Enable to randomise safe containers')
    booleanParam(name: 'ENABLE_GROUPED_ERROR_REPORT', defaultValue: false, description: 'Enable to generate grouped error report by container and file')
    booleanParam(name: 'ENABLE_AUTO_TRACKING', defaultValue: true, description: 'Enable build-time auto assignment of new specs and use frozen_containers_with_specs.yml. When ENABLE_AUTO_TRACKING_INTEGRATION_SPECS_ONLY is also on, only integration specs are auto-assigned.')
    booleanParam(name: 'ENABLE_AUTO_TRACKING_INTEGRATION_SPECS_ONLY', defaultValue: true, description: 'Requires ENABLE_AUTO_TRACKING. Rebuilds the frozen baseline from containers_with_specs.yml (minus integration_spec_group) so that only integration specs are auto-assigned. Unit and regular specs must be mapped in containers_with_specs.yml by developers.')
    booleanParam(name: 'ENABLE_BETWEEN_FILE_LEAK_DETECTION', defaultValue: true, description: 'Enable to detect between-file state leaks in randomized containers')
    string(name: 'RSPEC_SEEDS', defaultValue: '', description: 'Optional JSON map of container-name to seed for reproducible random order. Keys are container names from containers_with_specs.yml e.g. {"integration_spec_group":"12345","components_change":"67890"}. For parallel containers use container-index to target a specific split: {"components_support-0":"11111"}')
    booleanParam(name: 'ENABLE_WITHIN_FILE_ORDER_CHECK', defaultValue: true, description: 'Enable to run within-file order check for changed spec files only')
    string(name: 'CHANGE_TARGET', defaultValue: 'prestaging', description: 'Base branch for diff when running within-file order check (e.g. prestaging)')
    string(name: 'WITHIN_FILE_RANDOM_RUNS', defaultValue: '5', description: 'Number of random seed runs for within-file order check. Files >60s get reduced to 3; files >120s are skipped entirely.')
    booleanParam(name: 'ENABLE_PARALLEL_TESTS_BUILD', defaultValue: false, description: 'Enable parallel_tests gem for intra-pod parallelism (requires parallel_tests_workers in containers_with_specs.yml)')
    string(name: 'OVERRIDE_PARALLEL_WORKERS', defaultValue: '', description: 'Optional integer (e.g. "2" for all containers) or JSON map (e.g. {"components_csat": 4}) to override parallel_tests_workers from YAML. Ignored for unit_spec_group.')
    booleanParam(name: 'DISABLE_COVERAGE', defaultValue: false, description: 'Globally disable SimpleCov coverage reporting for this build')
    booleanParam(name: 'ENABLE_CI_BOOTSTRAP_SNAPSHOT', defaultValue: true, description: 'When enabled, create one bootstrap snapshot in syntax stage and let each pod restore with fallback.')
    string(name: 'RSPEC_POD_TEMPLATE', defaultValue: 'itildesk-rspec-v3-4-2-arm-jemalloc', description: 'Kubernetes pod template for RSpec execution')
  }
  stages {
    stage('Check Build Cause') {
      steps {
        script {
          // Restrict the jemalloc pod template to parallel_tests runs; keep the
          // regular arm pod as the default so PR and branch builds continue to
          // run on the image that is actively refreshed.
          env.EFFECTIVE_RSPEC_POD_TEMPLATE = params.ENABLE_PARALLEL_TESTS_BUILD ?
            (params.RSPEC_POD_TEMPLATE?.trim() ?: 'itildesk-rspec-v3-4-2-arm-jemalloc') :
            'itildesk-rspec-v3-4-2-arm'
          rspecRunType = params.RSPEC_RUN_TYPE
          echo "RSPEC_RUN_TYPE: ${rspecRunType}"
          def causes = currentBuild.rawBuild.getCauses()
          for(int i=0; i< causes.size(); i++) {
            def desc = causes[i].getShortDescription()
            echo "Cause #${i + 1}: ${desc}"
            if(causes[i].getShortDescription().contains('event')) {
              isTriggerByEvent = true
              break
            }
            if (desc?.toLowerCase().contains('freshservice runway')) {
              isTriggerByGithubActions = true
            }
          }

          if (isTriggerByGithubActions == true || ghprbCommentBody != null) {
            echo "Build is triggered by Github Action/github comment. Allowing run"
          } else {
            isTriggerByEvent = true
          }
        }
      }
    }
    stage("Check Task Dev Completion") {
      when {
        expression { isTriggerByEvent == false }
      }
      steps {
        script {
          issueKeys = getIssueKeysFromPrTitle(env.CHANGE_TITLE)
          github = new Github(this, REPO_URL, GITHUB_PERSONAL_TOKEN)
          latestCommitId = github.get_latest_commitId(env.CHANGE_ID)
          if(issueKeys.isEmpty()) {
            if( rspecRunType == 'default' || rspecRunType == 'full' ) {
              github.add_status(['state' : "failure", 'context' : "Rspec", 'description' : "SKIPPED due to task id is not there in title.", 'target_url' : ""], latestCommitId)
              github.add_status(["state" : "failure", "context": "Coverage for new changes", "description" : "SKIPPED due to task id is not there in title.", "target_url" : ""], latestCommitId)
              github.add_status(["state" : "failure", "context": "N+1 Check", "description" : "SKIPPED due to task id is not there in title.", "target_url" : ""], latestCommitId)
              github.add_status(["state" : "failure", "context": "SQL without account_id", "description" : "SKIPPED due to task id is not there in title.", "target_url" : ""], latestCommitId)
              github.add_status(["state" : "failure", "context": "Slow Specs", "description" : "SKIPPED due to task id is not there in title.", "target_url" : ""], latestCommitId)
            } else {
              github.add_status(['state' : "failure", 'context' : "Impacted Rspec [Predicted]", 'description' : "SKIPPED due to task id is not there in title.", 'target_url' : ""], latestCommitId)
            }

          } else {
            is_all_task_completed = isAllTasksDevCompleted(env.CHANGE_TITLE, issueKeys)
            if(is_all_task_completed == true || ghprbCommentBody != null) {
              if( rspecRunType == 'default' || rspecRunType == 'full' || ghprbCommentBody != null) {
                github.add_status(["state" : "pending", "context": "Rspec", "description" : "Rspec is running", "target_url" : env.BUILD_URL], latestCommitId)
                github.add_status(["state" : "pending", "context": "Coverage for new changes", "description" : "Result will be updated after Rspec run", "target_url" : ""], latestCommitId)
                github.add_status(["state" : "pending", "context": "N+1 Check", "description" : "Result will be updated after Rspec run", "target_url" : ""], latestCommitId)
                github.add_status(["state" : "pending", "context": "SQL without account_id", "description" : "Result will be updated after Rspec run", "target_url" : ""], latestCommitId)
                github.add_status(["state" : "pending", "context": "Slow Specs", "description" : "Result will be updated after Rspec run", "target_url" : ""], latestCommitId)
              } else {
                github.add_status(["state" : "pending", "context": "Impacted Rspec [Predicted]", "description" : "Result will be updated after Rspec run", "target_url" : env.BUILD_URL], latestCommitId)
              }
              start_rspec = true
            } else {
              if( rspecRunType == 'default' || rspecRunType == 'full' ) {
                github.add_status(['state' : "failure", 'context' : "Rspec", 'description' : "Rspec run SKIPPED due to Ticket status is not Dev completed. Comment rerun tests to run.", 'target_url' : ""], latestCommitId)
                github.add_status(["state" : "failure", "context": "Coverage for new changes", "description" : "Rspec run SKIPPED due to Ticket status is not Dev completed. Comment rerun tests to run.", "target_url" : ""], latestCommitId)
                github.add_status(["state" : "failure", "context": "N+1 Check", "description" : "N+1 Check SKIPPED due to Ticket status is not Dev completed. Comment rerun tests to run.", "target_url" : ""], latestCommitId)
                github.add_status(["state" : "failure", "context": "SQL without account_id", "description" : "SQL Without AccountId SKIPPED due to Ticket status is not Dev completed. Comment rerun tests to run.", "target_url" : ""], latestCommitId)
                github.add_status(["state" : "failure", "context": "Slow Specs", "description" : "Slow Specs SKIPPED due to Ticket status is not Dev completed. Comment rerun tests to run.", "target_url" : ""], latestCommitId)
              } else {
                github.add_status(["state" : "failure", "context": "Impacted Rspec [Predicted]", "description" : "Impacted Rspec run SKIPPED due to Ticket status is not Dev completed. Comment rerun tests to run.", "target_url" : ""], latestCommitId)
              }
            }
          }
          
        }
      }
    }
    stage("Check only frontend changes") {
      when {
        beforeAgent true
        expression { is_all_task_completed == true || isTriggerByEvent == false }
      }
      agent {
        kubernetes {
            inheritFrom env.EFFECTIVE_RSPEC_POD_TEMPLATE
            defaultContainer env.EFFECTIVE_RSPEC_POD_TEMPLATE
            label env.EFFECTIVE_RSPEC_POD_TEMPLATE
        }
      }
      options {
        retry(2)
      }
      steps {
        script {
          // Use shared-library gitCheckout so the pod's local branch is fast-forwarded
          // to origin (via `git pull`). The previous inline `git fetch + git checkout`
          // did not fast-forward, which could read a stale `containers_with_specs.yml`
          // on pod images that pre-bake a local branch.
          def checkoutBranch = (env.CHANGE_BRANCH ?: 'prestaging').toString()
          itildeskEnvSetupV3.sshSetup()
          itildeskEnvSetupV3.gitCheckout(checkoutBranch)

          def containersConfigPath = 'spec/containers_with_specs.yml'
          def containersConfigFile = 'containers_with_specs.yml'
          if (params.ENABLE_AUTO_TRACKING) {
            custom_stages = StagesListV3(github, latestCommitId)
            if (params.ENABLE_AUTO_TRACKING_INTEGRATION_SPECS_ONLY) {
              custom_stages.prepareIntegrationAutoTrackBaseline()
            }
            custom_stages.downloadExecutionTimeReportAndStash()
            custom_stages.autoAssignNewSpecs()
            containersConfigPath = 'spec/frozen_containers_with_specs.yml'
            containersConfigFile = 'frozen_containers_with_specs.yml'
          }

          sh """#!/bin/bash
            source /etc/profile.d/rvm.sh
            cd /home/jenkins/itildesk
	        git diff origin/$CHANGE_TARGET... --name-only '*.rb'| tr '\n' ' ' > changed_files.txt
	        git diff --diff-filter=ACMR origin/$CHANGE_TARGET... --name-only '*.rb'| grep -E '.*spec/.*_spec\\.rb\$' | tr '\n' ' ' > modified_specs.txt
	        aws s3 cp s3://fservice-test/logs/crystalball/prestaging.zip prestaging_mapping.zip
	        unzip -o prestaging_mapping.zip
	        gem install test_file_finder -v 0.2.1
	        RSPEC_MODIFIED_SPEC_PATH=modified_specs.txt RSPEC_CHANGED_FILES_PATH=changed_files.txt RSPEC_TESTS_MAPPING_PATH=crystalball_mapping/final_mapping.json RSPEC_MATCHING_TESTS_PATH=matched_test scripts/spec/predictive_tests
	        RSPEC_MATCHING_TESTS_PATH=matched_test RSPEC_CONTAINER_MAP_PATH=container_spec_map.json RSPEC_CONTAINERS_CONFIG_PATH=${containersConfigPath} scripts/spec/generate_spec_container_map
	        aws s3 cp container_spec_map.json s3://fservice-test/repository/itildesk/${env.CHANGE_BRANCH ?: env.BRANCH}-predicted-${env.BUILD_NUMBER}/container_spec_map.json
            aws s3 cp matched_test s3://fservice-test/repository/itildesk/${env.CHANGE_BRANCH ?: env.BRANCH}-${env.BUILD_NUMBER}/matched_test
            cp ${containersConfigPath} $WORKSPACE/${containersConfigFile}
            if [ -f spec/randomized_containers.yml ]; then
              cp spec/randomized_containers.yml $WORKSPACE
            fi
            cp container_spec_map.json $WORKSPACE
          """
          container_with_specs = readYaml file: containersConfigFile
          container_spec_map = readJSON file: 'container_spec_map.json'

          // Download baseline snapshot for within-file order check if enabled
          if (params.ENABLE_WITHIN_FILE_ORDER_CHECK) {
            def changeTarget = (params.CHANGE_TARGET ?: 'prestaging').toString()

            // Download baseline snapshot from S3
            sh """#!/bin/bash
              aws s3 cp s3://fservice-test/itildesk_slow_specs_baseline_snapshot.json.gz \${WORKSPACE}/itildesk_slow_specs_baseline_snapshot.json.gz || true
              if [ -f \${WORKSPACE}/itildesk_slow_specs_baseline_snapshot.json.gz ]; then
                gunzip -f \${WORKSPACE}/itildesk_slow_specs_baseline_snapshot.json.gz
              fi
            """

            // Pre-compute changed specs filtered against baseline
            rspecCommon.getAndStashChangedSpecsFromBaseline(
              branch: env.CHANGE_BRANCH.toString(),
              changeTarget: changeTarget,
              baselineFile: 'itildesk_slow_specs_baseline_snapshot.json',
              stashName: 'changed_specs_for_ordercheck'
            )
          }

          // Load randomized containers configuration
          try {
            if ( params.ENABLE_RANDOMISATION_FOR_SAFE_CONTAINERS && fileExists('randomized_containers.yml')) {
              def randomized_config = readYaml file: 'randomized_containers.yml'
              if (randomized_config && randomized_config.containsKey('randomized_containers')) {
                randomized_containers_list = randomized_config['randomized_containers']
                echo "✓ Loaded ${randomized_containers_list.size()} containers for randomization"
              } else {
                echo "⚠ Warning: randomized_containers.yml exists but missing 'randomized_containers' key. No containers will be randomized."
              }
            } else {
              echo "ℹ randomized_containers.yml not found. No containers will be randomized."
            }
          } catch (Exception e) {
            echo "⚠ Warning: Failed to load randomized_containers.yml: ${e.message}. No containers will be randomized."
          }

          rspecRunType = validateContainerSpecMap(rspecRunType)

          echo "Container Spec Map :: ${container_spec_map}"
          def fileNames = sh returnStdout: true, script: "cd /home/jenkins/itildesk; git diff origin/$CHANGE_TARGET... --name-only"
          fileNames = Arrays.asList(fileNames.split("\n"))
          onlyFrontendChanges = fileNames.every { fileName -> FRONTEND_ONLY_PREFIXES.any { fileName.startsWith(it) } || FRONTEND_ONLY_FILES.contains(fileName) }
          if (onlyFrontendChanges) {
            reportFrontendOnlyStatuses()
          } else {
            assetPrecompile = fileNames.any { it.contains('.svg') }
          }
        }
      }
    }
    stage('Syntax error check') {
      when {
        expression { start_rspec == true && onlyFrontendChanges == false }
      }
      agent {
        kubernetes {
          inheritFrom env.EFFECTIVE_RSPEC_POD_TEMPLATE
          defaultContainer env.EFFECTIVE_RSPEC_POD_TEMPLATE
          label env.EFFECTIVE_RSPEC_POD_TEMPLATE
        }
      }
      steps {
        script {
          custom_stages = StagesListV3(github, latestCommitId)
          def checkoutBranch = (env.CHANGE_BRANCH ?: 'prestaging').toString()
          itildeskEnvSetupV3.sshSetup()
          itildeskEnvSetupV3.gitCheckout(checkoutBranch)

          sh """#!/bin/bash
            cd /home/jenkins/itildesk
            source /etc/profile.d/rvm.sh
            if [[ "\$JOB_NAME" =~ "PR-" ]]; then
              if [[ "\$(git diff origin/\$CHANGE_TARGET... --name-only)" =~ "Gemfile" ]]; then
                echo "Gemfile changed, clearing bundler git cache"
                rm -rf /usr/local/rvm/gems/ruby-3.4.2@itildesk/cache/bundler/git/
              fi
            else
              if [[ "\$(git diff origin/prestaging... --name-only)" =~ "Gemfile" ]]; then
                echo "Gemfile changed, clearing bundler git cache"
                rm -rf /usr/local/rvm/gems/ruby-3.4.2@itildesk/cache/bundler/git/
              fi
            fi
            bundle check || bundle install
          """

          def checks = [:]
          checks['Syntax error check'] = {
            syntaxErrorCheck = custom_stages.syntaxErrorCheck()
          }
          checks['Duplicate specs check'] = {
            isDuplicateSpecs = custom_stages.isDuplicateSpecsFound()
          }
          if (params.ENABLE_CI_BOOTSTRAP_SNAPSHOT) {
            checks['Prepare bootstrap snapshot'] = {
              try {
                def snapshotBranch = (env.CHANGE_BRANCH ?: 'prestaging').toString()
                PrepareDbSnapshotV3(branch: snapshotBranch)
              } catch (Exception e) {
                echo "WARNING: bootstrap snapshot prepare failed. Pods will use fallback db:bootstrap. Error: ${e.message}"
              }
            }
          }
          parallel checks
          if (syntaxErrorCheck) {
            github.add_status(['state' : "failure", 'context' : "Rspec", 'description' : "Kindly check the syntax error", 'target_url' : "${env.BUILD_URL}/artifact/syntax_error.txt"], latestCommitId)
            github.add_status(["state" : "failure", "context": "Coverage for new changes", "description" : "Kindly check the syntax error", "target_url" : "${env.BUILD_URL}/artifact/syntax_error.txt"], latestCommitId)
            github.add_status(["state" : "failure", "context": "N+1 Check", "description" : "Kindly check the syntax error", "target_url" : "${env.BUILD_URL}/artifact/syntax_error.txt"], latestCommitId)
            github.add_status(["state" : "failure", "context": "SQL without account_id", "description" : "Kindly check the syntax error", "target_url" : "${env.BUILD_URL}/artifact/syntax_error.txt"], latestCommitId)
            github.add_status(["state" : "failure", "context": "Slow Specs", "description" : "Kindly check the syntax error", "target_url" : "${env.BUILD_URL}/artifact/syntax_error.txt"], latestCommitId)
            error("Syntax error found in the code. Please fix it before proceeding with the tests. File has attached to the build.")
          }
          if (isDuplicateSpecs) {
            github.add_status(['state' : "failure", 'context' : "Rspec", 'description' : "Duplicate specs found", 'target_url' : "${env.BUILD_URL}/artifact/duplicate_specs.txt"], latestCommitId)
            github.add_status(["state" : "failure", "context": "Coverage for new changes", "description" : "Duplicate specs found", "target_url" : "${env.BUILD_URL}/artifact/duplicate_specs.txt"], latestCommitId)
            github.add_status(["state" : "failure", "context": "N+1 Check", "description" : "Duplicate specs found", "target_url" : "${env.BUILD_URL}/artifact/duplicate_specs.txt"], latestCommitId)
            github.add_status(["state" : "failure", "context": "SQL without account_id", "description" : "Duplicate specs found", "target_url" : "${env.BUILD_URL}/artifact/duplicate_specs.txt"], latestCommitId)
            github.add_status(["state" : "failure", "context": "Slow Specs", "description" : "Duplicate specs found", "target_url" : "${env.BUILD_URL}/artifact/duplicate_specs.txt"], latestCommitId)
            error("Duplicate specs found. Please fix it before proceeding with the tests. File has attached to the build.")
          }
        }
      }
    }
    stage('Rspec Run V3') {
      when {
        expression { start_rspec == true && onlyFrontendChanges == false }
      }
      stages {
        stage('Asset precompile') {
          when {
            beforeAgent true
            expression { assetPrecompile == true }
          }
          agent {
            kubernetes {
              inheritFrom 'itildesk-rspec-asset-precompile'
              defaultContainer 'itildesk-rspec-asset-precompile'
              label 'itildesk-rspec-asset-precompile'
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
        stage('Run rakes') {
          parallel {
            stage('Run full Rspecs') {
              when {
                beforeAgent true
                expression { rspecRunType == 'default' || rspecRunType == 'full' }
              }
              steps {
                script {
                  def startTime = System.currentTimeMillis()
                  def tasks = buildFullRspecTasks()
                  tasks["spec:unit"] = {
                    retry(2) {
                      node(env.EFFECTIVE_RSPEC_POD_TEMPLATE) {
                        container(env.EFFECTIVE_RSPEC_POD_TEMPLATE) {
                          custom_stages = StagesListV3(github, latestCommitId)
                          custom_stages.run_unit("spec:unit")
                        }
                      }
                    }
                  }
                  parallel tasks
                  def endTime = System.currentTimeMillis()
                  fullRspecDuration = (endTime - startTime) / 1000
                  echo "Full rspec rake tasks took ${fullRspecDuration} seconds"
                }
              }
            }
            stage('Run predicted Rspecs') {
              when {
                beforeAgent true
                expression { rspecRunType == 'default' || rspecRunType == 'predicted' }
              }
              steps {
                script {
                  def predictedStartTime = System.currentTimeMillis()
                  predictedRspecDuration = 0

                  catchError(buildResult: 'SUCCESS', stageResult: 'FAILURE') {
                    try {
                      def predictedTasks = buildPredictedRspecTasks()
                      parallel predictedTasks
                      def predictedEndTime = System.currentTimeMillis()
                      predictedRspecDuration = (predictedEndTime - predictedStartTime) / 1000
                      echo "Predicted rspec rake tasks took ${predictedRspecDuration} seconds"
                    } catch (e) {
                      predictedRspecDuration = 99999999
                      throw e
                    }
                  }
                }
              }
            }
            stage('Within-file Order Dependency Check') {
              when {
                beforeAgent true
                expression { params.ENABLE_WITHIN_FILE_ORDER_CHECK == true && (rspecRunType == 'default' || rspecRunType == 'full') }
              }
              agent {
                kubernetes {
                  inheritFrom env.EFFECTIVE_RSPEC_POD_TEMPLATE
                  defaultContainer env.EFFECTIVE_RSPEC_POD_TEMPLATE
                  label env.EFFECTIVE_RSPEC_POD_TEMPLATE
                }
              }
              steps {
                script {
                  
                  def checkData = rspecCommon.getChangedSpecsFromStash('changed_specs_for_ordercheck')
                  
                  if (!checkData || !checkData.hasResults) {
                    echo "Within-file order check: no changed spec files found in baseline. Skipping."
                    return
                  }
                  
                  def filesToCheck = checkData.filteredSpecs
                  echo "Running within-file order check on ${filesToCheck.size()} changed specs (new specs not in baseline)"

                  catchError(buildResult: 'SUCCESS', stageResult: 'SUCCESS') {
                    WithinFileOrderCheck(
                      branch: env.CHANGE_BRANCH.toString(),
                      specFiles: filesToCheck,
                      executionTimes: checkData.executionTimes,
                      randomRuns: params.WITHIN_FILE_RANDOM_RUNS,
                      title: 'Within-file Order Dependency Check (new specs)',
                      reportDir: 'ordercheck_reports',
                      stashName: 'within_file_ordercheck',
                      meta: [
                        'Change target': checkData.changeTarget,
                        'Total changed specs': checkData.allChangedSpecs.size(),
                        'New specs (not in baseline)': filesToCheck.size()
                      ]
                    )
                  }
                }
              }
            }
          }
        }
        
        stage('Merge logs') {
          agent {
            kubernetes {
              inheritFrom env.EFFECTIVE_RSPEC_POD_TEMPLATE
              defaultContainer env.EFFECTIVE_RSPEC_POD_TEMPLATE
              label env.EFFECTIVE_RSPEC_POD_TEMPLATE
              retries 2
            }
          }
          stages {
            stage('Find errors') {
              steps {
                script {
                  custom_stages = StagesListV3(github, latestCommitId)

                  // Unstash order check results before processing errors
                  if (params.ENABLE_WITHIN_FILE_ORDER_CHECK) {
                    try {
                      echo "📥 Unstashing within-file order check results..."
                      unstash 'within_file_ordercheck'
                      echo "✅ Order check results available in workspace"

                      // Verify the critical files exist
                      if (fileExists('ordercheck_reports/order_dependency_detected.txt')) {
                        // Read only for diagnostic logging; consumed later by findNewErrors()
                        def flagValue = readFile('ordercheck_reports/order_dependency_detected.txt').trim()
                        echo "   order_dependency_detected.txt = ${flagValue}"
                      }
                    } catch (e) {
                      echo "⚠️ Could not unstash order check results: ${e.message}"
                      echo "   Continuing with RSpec-only error detection"
                    }
                  }

                  if (rspecRunType == 'default' || rspecRunType == 'full') {
                    custom_stages.findNewErrors()
                  }
                  if (rspecRunType == 'default' || rspecRunType == 'predicted') {
                    custom_stages.findPredictedNewErrors()
                  }
                }
              }
            }
            stage('Analysis') {
              steps {
                script {
                  def phase2 = [:]
                  phase2['Merge coverage'] = {
                    custom_stages.mergeRspecCoverage()
                  }
                  phase2['Find N plus one errors'] = {
                    custom_stages.detectNPlusOneErrors()
                  }
                  phase2['Find SQL Without AccountId'] = {
                    custom_stages.findSqlWithoutAccountId()
                  }
                  if (rspecRunType == 'default' || rspecRunType == 'full') {
                    phase2['Generate Execution Time Report'] = {
                      custom_stages.generateExecutionTimeReport('json_reports', env.WORKSPACE)
                    }
                  }
                  if (rspecRunType == 'default') {
                    phase2['Rerun Failed Specs Predicted'] = {
                      custom_stages.run_predicted_rspec_rerun()
                    }
                  }
                  parallel phase2
                }
              }
            }
            stage('Reporting') {
              steps {
                script {
                  def phase3 = [:]
                  if (rspecRunType == 'default' || rspecRunType == 'full') {
                    phase3['Send report'] = {
                      custom_stages.sendReport()
                    }
                    phase3['Trigger intake bot'] = {
                      github.add_comment(env.CHANGE_ID, 'rerun intake_bot')
                    }
                  }
                  phase3['Log Crystalball Accuracy'] = {
                    custom_stages.logMappingAccuracy(fullRspecDuration, predictedRspecDuration, logAccuracy)
                  }
                  parallel phase3
                }
              }
            }
          }
        }
      }
    }
    stage('Consolidate results') {
      when {
        beforeAgent true
        expression { params.ENABLE_WITHIN_FILE_ORDER_CHECK == true || params.ENABLE_BETWEEN_FILE_LEAK_DETECTION == true }
      }
      agent any
      steps {
        script {
          echo "Consolidating results"

          // Try to unstash within-file order check results
          try {
            unstash 'within_file_ordercheck'
            echo "Unstashed within_file_ordercheck"
          } catch (e) {
            echo "Could not unstash within_file_ordercheck: ${e}"
          }

          // Unstash rspec results HTML
          try {
            unstash 'rspec_results_html'
            echo "Unstashed rspec_results_html"
          } catch (e) {
            echo "Could not unstash rspec_results_html: ${e}"
          }

          def leakDetectionHtmlFiles = []
          if (params.ENABLE_BETWEEN_FILE_LEAK_DETECTION) {
            def containerNames = container_with_specs?.keySet() as List ?: []
            for (int i = 0; i < containerNames.size(); i++) {
              def containerName = containerNames[i]
              def leakStashName = "leak-detection-${containerName}"
              try {
                unstash leakStashName
                def htmlPath = "leak_detection_reports/${containerName}/leak_detection_report.html"
                if (fileExists(htmlPath)) {
                  leakDetectionHtmlFiles << htmlPath
                }
              } catch (e) {
                // Expected when a container did not produce leak-detection output.
              }
            }
          }

          rspecCommon.consolidateRspecResults(leakDetectionHtmlFiles: leakDetectionHtmlFiles)
        }
      }
    }
    stage('Cleanup') {
      when {
        beforeAgent true
        expression { params.ENABLE_CI_BOOTSTRAP_SNAPSHOT == true }
      }
      agent {
        kubernetes {
          inheritFrom env.EFFECTIVE_RSPEC_POD_TEMPLATE
          defaultContainer env.EFFECTIVE_RSPEC_POD_TEMPLATE
          label env.EFFECTIVE_RSPEC_POD_TEMPLATE
        }
      }
      steps {
        script {
          catchError(buildResult: 'SUCCESS', stageResult: 'SUCCESS') {
            CleanupDbSnapshotV3()
          }
        }
      }
    }
  }
}

/**
* Method to find the build is triggered by rerun tests comment
*
* return [String] COMMENT_TEXT : comment which is used for rerun the rspec ('rerun tests')
*/
def isTriggerByComment() {
    def causes = currentBuild.rawBuild.causes
    def COMMENT_TEXT = null
    causes.each { cause ->
        if (cause instanceof com.adobe.jenkins.github_pr_comment_build.GitHubPullRequestCommentCause) {
            COMMENT_TEXT = cause.getCommentBody()
        }
    }
    return COMMENT_TEXT
}
/**
* Method to get the github token for which token limit is not exceeded.
*
* return [String] valid_token : Token for which limit is not exceeded.
*/
def get_credentials(credentials) {
  def valid_token = null
  def token_hash = [:]
  credentials.find { def credential ->
    def response = checkApiRateLimit(credential)
    token_hash[response[0]] = response[1]
  }
  def least_percentage = token_hash.values().min()
  print("Least Percentage:" + least_percentage.toString())
  valid_token = token_hash.find { it.value == least_percentage }.key
  return valid_token
}

/**
* Method to check api limit of github tokens.
*
* return [Array] [ valid_token, percentage ]: valid_token for which api limit is not exceeded & percentage of token limit for the valid_token.
*/
def checkApiRateLimit(credentialsId) {
  githubPersonalToken = ""
  withCredentials([string(credentialsId: credentialsId, variable: 'GITHUB_PERSONAL_TOKEN_TMP')]) {
    githubPersonalToken = GITHUB_PERSONAL_TOKEN_TMP
  }
  response = httpRequest acceptType: 'APPLICATION_JSON', customHeaders: [[name: 'Authorization', value: "token $githubPersonalToken"]], contentType: 'TEXT_HTML', ignoreSslErrors: true, url: "https://api.github.com/rate_limit"
  echo response.content.toString()
  responseDetails = readJSON(text: response.content.toString())
  limit = responseDetails['rate']['limit']
  used = responseDetails['rate']['used']
  percentage = (used/limit) * 100
  echo "Percentage: " + percentage.toString()
  return [githubPersonalToken, percentage]
}

@NonCPS
/**
 * Method to get issue keys from PR title
 *
 * @param[string] Title of the PR under test
 *
 * @return[Array] Array of issue title matched from PR title
 */
def getIssueKeysFromPrTitle(prTitle) {
  def matcher = (prTitle =~ /FS-\d+/)
  if(matcher) {
    return matcher[0..-1]
  } else {
    return []
  }
}

/**
 * Method to check all tasks related to the PR are in Dev completed or above status
 *
 * @params [string] prTitle Title of the PR
 *
 * @return [Boolean] True if Task crossed dev complete status, false otherwise
 */

def isAllTasksDevCompleted(prTitle, issueKeys) {
  def isPrRunCI = true
  for (int i = 0; i < issueKeys.size(); i++) {
        def issueKey = issueKeys[i]
        def frIssuesResponse = httpRequest acceptType: 'APPLICATION_JSON', contentType: 'APPLICATION_JSON', customHeaders: [[maskValue: true, name: 'Authorization', value: "Token token=${FRESHRELEASE_TOKEN}"]], responseHandle: 'LEAVE_OPEN', url: "https://freshworks.freshrelease.com/FS/issues/${issueKey}"
        echo frIssuesResponse.content
        def frIssuesJson = readJSON text: frIssuesResponse.content
        def status_id = frIssuesJson["issue"]["status_id"]
        echo status_id.toString()
        def ids = [7233, 48848, 48849, 48850, 48856, 67, 299, 352, 353, 38255, 48857, 528] // Dev Completed:7233, Ready for Dev Review:48848, In Dev Review:48849, Dev Review Changes Required:48850, Dev Done, QA Pre-check:48856, Ready to Test:67, In Testing (Branch):299, In Testing (Mobile App):352, Verified in Branch:353, Ready for Demo:38255, PO Accepted:48857, Branch DOD:528
        if(!ids.contains(status_id)) {
          isPrRunCI = false
          break
        }
  }
  return isPrRunCI
}

/**
 * Method to check the current branch is run in v3
 *
 * @params [string] branchName current branch name
 *
 * @return [Boolean] True if the branch is marked to run in v3
 */

def findSquadRunInV3(branchName) {
  squads = env.SQUADS_RUN_IN_V3.split(",")
  if(squads.contains('all')) {
    return true
  }
  for(squadName in squads) {
    if(branchName.toLowerCase().startsWith(squadName)) {
      return true
    }
  }
}

/**
 * Find the seed for a given task from the seed map.
 * Uses a contains check with most-specific-match priority:
 *   1. "rakeName-currentIndex" (e.g. "components_support-0") for targeting a specific parallel split
 *   2. "rakeName" (e.g. "components_support") for all splits of that container
 *
 * @param seedMap Map of user-provided container names to seeds
 * @param rakeName The container/rake name from containers_with_specs.yml
 * @param currentIndex The current parallel split index
 * @return The seed string, or null if no match found
 */
def findSeedForTask(seedMap, rakeName, currentIndex) {
  if (!seedMap) return null
  // Most specific: check "rakeName-currentIndex" first
  def specificKey = "${rakeName}-${currentIndex}"
  def seed = seedMap.find { key, val -> specificKey.contains(key) }?.value
  if (seed) return seed.toString()
  // Fallback: check plain container name
  seed = seedMap.find { key, val -> rakeName.contains(key) }?.value
  return seed?.toString()
}

/**
 * Validate container_spec_map and determine rspecRunType fallback.
 */
def validateContainerSpecMap(currentRunType) {
  if (!container_spec_map || container_spec_map.isEmpty()) {
    echo "container_spec_map is empty"
    if (currentRunType == 'predicted' || currentRunType == 'default') {
      github.add_status(["state" : "failure", "context": "Impacted Rspec [Predicted]", "description" : "Impacted Rspec run SKIPPED because container_spec_map is empty. Check Rspec results.", "target_url" : ""], latestCommitId)
    }
    return 'full'
  }
  echo "container_spec_map has data"
  def totalSpecCount = container_spec_map.values().collect { it.size() }.sum()
  echo "container_spec_map has data with ${totalSpecCount} total specs"
  if (totalSpecCount > MAX_PREDICTED_SPEC_COUNT) {
    echo "container_spec_map exceeds ${MAX_PREDICTED_SPEC_COUNT} specs (${totalSpecCount}), falling back to full rspec"
    if (currentRunType == 'predicted' || currentRunType == 'default') {
      github.add_status(["state" : "failure", "context": "Impacted Rspec [Predicted]", "description" : "Impacted Rspec run SKIPPED because predicted specs count (${totalSpecCount}) exceeds ${MAX_PREDICTED_SPEC_COUNT}. Check Rspec results.", "target_url" : ""], latestCommitId)
    }
    return 'full'
  }
  return currentRunType
}

/**
 * Report success statuses when only frontend changes are detected.
 */
def reportFrontendOnlyStatuses() {
  github.add_status(["state" : "success", "context": "Rspec", "description" : "Rspec is skipped due to only frontend changes", "target_url" : env.BUILD_URL], latestCommitId)
  github.add_status(["state" : "success", "context": "Coverage for new changes", "description" : "Rspec Coverage is skipped due to only frontend changes", "target_url" : ""], latestCommitId)
  github.add_status(["state" : "success", "context": "N+1 Check", "description" : "N+1 Check is skipped due to only frontend changes", "target_url" : ""], latestCommitId)
  github.add_status(["state" : "success", "context": "SQL without account_id", "description" : "SQL Without AccountId Check is skipped due to only frontend changes", "target_url" : ""], latestCommitId)
  github.add_status(["state" : "success", "context": "Slow Specs", "description" : "Slow Specs check is skipped due to only frontend changes", "target_url" : ""], latestCommitId)
}

/**
 * Build the parallel tasks map for full rspec runs.
 */
def buildFullRspecTasks() {
  def rakeNames = container_with_specs.keySet() as List
  rakeNames = rakeNames.findAll { it != 'unit_spec_group' && !it.startsWith('exclude_') && !it.startsWith('excluded_') }
  def tasks = [:]

  def seedMap = [:]
  if (params.RSPEC_SEEDS?.trim()) {
    try {
      seedMap = readJSON text: params.RSPEC_SEEDS
      echo "ℹ Loaded seed map with ${seedMap.size()} entries: ${seedMap.keySet().join(', ')}"
    } catch (Exception e) {
      echo "⚠ Warning: Failed to parse RSPEC_SEEDS JSON: ${e.message}. No seeds will be applied."
    }
  }

  def valid_randomized_containers = []
  if (params.ENABLE_RANDOMISATION_FOR_SAFE_CONTAINERS && randomized_containers_list) {
    randomized_containers_list.each { containerName ->
      if (container_with_specs.containsKey(containerName)) {
        valid_randomized_containers.add(containerName)
      } else {
        echo "⚠ Warning: Container '${containerName}' in randomized_containers.yml does not exist in frozen_containers_with_specs.yml. Skipping."
      }
    }
    if (valid_randomized_containers.size() > 0) {
      echo "ℹ ${valid_randomized_containers.size()} containers will be randomized: ${valid_randomized_containers.join(', ')}"
    }
  }

  def leakDetectionContainerPrefixes = ['auto_container_', 'integration_']

  rakeNames.each { def rakeName ->
    int parallel_count = 1
    int parallel_tests_workers = 0
    boolean randomize = false

    if(container_with_specs[rakeName].containsKey('parallel_count')) {
      parallel_count = container_with_specs[rakeName]['parallel_count']
    }
    if(container_with_specs[rakeName].containsKey('parallel_tests_workers')) {
      parallel_tests_workers = container_with_specs[rakeName]['parallel_tests_workers']
    }

    if (params.OVERRIDE_PARALLEL_WORKERS?.trim() && rakeName != 'unit_spec_group') {
      def overrideVal = params.OVERRIDE_PARALLEL_WORKERS.trim()
      if (overrideVal.isInteger()) {
        parallel_tests_workers = overrideVal.toInteger()
      } else if (overrideVal.startsWith('{')) {
        def overrideMap = readJSON text: overrideVal
        if (overrideMap.containsKey(rakeName)) {
          parallel_tests_workers = overrideMap[rakeName].toInteger()
        }
      }
    }

    if((params.ENABLE_RANDOMISATION_FOR_SAFE_CONTAINERS && valid_randomized_containers.contains(rakeName)) || leakDetectionContainerPrefixes.any { rakeName.contains(it) }) {
      randomize = true
      echo "ℹ Container '${rakeName}' will be randomized"
    }

    for(int i=0; i < parallel_count; i++) {
      Integer current_index = i
      def seed = findSeedForTask(seedMap, rakeName, current_index)

      if(params.ENABLE_PARALLEL_TESTS_BUILD && parallel_tests_workers > 0) {
        def taskLabel = parallel_count > 1 ?
          "${rakeName}-${parallel_count}-${current_index}-${parallel_tests_workers}w" :
          "${rakeName}-${parallel_tests_workers}w"
        echo "ℹ Container '${rakeName}' pod ${current_index}: parallel_tests with ${parallel_tests_workers} workers"
        tasks[taskLabel] = {
          retry(2) {
            node(env.EFFECTIVE_RSPEC_POD_TEMPLATE) {
              container(env.EFFECTIVE_RSPEC_POD_TEMPLATE) {
                custom_stages = StagesListV3(github, latestCommitId)
                custom_stages.run_rspec_parallel("${rakeName}-${parallel_count}-${current_index}", parallel_tests_workers, randomize, seed)
              }
            }
          }
        }
      } else {
        tasks["${rakeName}-${parallel_count}-${current_index}"] = {
          retry(2) {
            node(env.EFFECTIVE_RSPEC_POD_TEMPLATE) {
              container(env.EFFECTIVE_RSPEC_POD_TEMPLATE) {
                custom_stages = StagesListV3(github, latestCommitId)
                custom_stages.run_rspec("${rakeName}-${parallel_count}-${current_index}", randomize, seed)
                if (randomize && params.ENABLE_BETWEEN_FILE_LEAK_DETECTION) {
                  try {
                    def leakDetector = BetweenFileLeakDetection()
                    leakDetector.detect_for_completed_container(
                      branch: env.CHANGE_BRANCH.toString(),
                      containerName: rakeName,
                      runIndex: current_index,
                      containerPrefixes: leakDetectionContainerPrefixes,
                      maxDiagnosticNodes: 10
                    )
                  } catch (Exception e) {
                    echo "⚠ Early leak detection skipped for '${rakeName}': ${e.message}"
                  }
                }
              }
            }
          }
        }
      }
    }
  }
  return tasks
}

/**
 * Build the parallel tasks map for predicted rspec runs.
 */
def buildPredictedRspecTasks() {
  def predictedRakeNames = container_spec_map.keySet() as List
  predictedRakeNames = predictedRakeNames.findAll { !it.startsWith('exclude_') && !it.startsWith('excluded_') }
  def predictedTasks = [:]

  def predictedSeedMap = [:]
  if (params.RSPEC_SEEDS?.trim()) {
    try {
      predictedSeedMap = readJSON text: params.RSPEC_SEEDS
    } catch (Exception e) {
      echo "⚠ Warning: Failed to parse RSPEC_SEEDS JSON for predicted runs: ${e.message}."
    }
  }

  def valid_randomized_containers_predicted = []
  if (params.ENABLE_RANDOMISATION_FOR_SAFE_CONTAINERS && randomized_containers_list) {
    randomized_containers_list.each { containerName ->
      if (container_with_specs.containsKey(containerName)) {
        valid_randomized_containers_predicted.add(containerName)
      }
    }
    if (valid_randomized_containers_predicted.size() > 0) {
      echo "ℹ Predicted runs: ${valid_randomized_containers_predicted.size()} containers will be randomized"
    }
  }

  predictedRakeNames.each { def predictedRakeName ->
    int predictedParallelCount = 1
    int parallel_tests_workers = 0
    boolean randomize = false

    if(container_with_specs[predictedRakeName].containsKey('parallel_count')) {
      predictedParallelCount = container_with_specs[predictedRakeName]['parallel_count']
    }
    if(container_with_specs[predictedRakeName].containsKey('parallel_tests_workers')) {
      parallel_tests_workers = container_with_specs[predictedRakeName]['parallel_tests_workers']
    }

    if(params.ENABLE_RANDOMISATION_FOR_SAFE_CONTAINERS && valid_randomized_containers_predicted.contains(predictedRakeName)) {
      randomize = true
      echo "ℹ Predicted container '${predictedRakeName}' will be randomized"
    }
    def rakeNamePredicted = "${predictedRakeName}_predicted"

    for(int i=0; i < predictedParallelCount; i++) {
      Integer current_index = i
      def seed = findSeedForTask(predictedSeedMap, predictedRakeName, current_index)

      if(params.ENABLE_PARALLEL_TESTS_BUILD && parallel_tests_workers > 0) {
        def taskLabel = predictedParallelCount > 1 ?
          "${rakeNamePredicted}-${predictedParallelCount}-${current_index}-${parallel_tests_workers}w" :
          "${rakeNamePredicted}-${parallel_tests_workers}w"
        predictedTasks[taskLabel] = {
          retry(2) {
            node(env.EFFECTIVE_RSPEC_POD_TEMPLATE) {
              container(env.EFFECTIVE_RSPEC_POD_TEMPLATE) {
                custom_stages = StagesListV3(github, latestCommitId, true)
                custom_stages.run_rspec_parallel("${rakeNamePredicted}-${predictedParallelCount}-${current_index}", parallel_tests_workers, randomize, seed)
              }
            }
          }
        }
      } else {
        predictedTasks["${rakeNamePredicted}-${predictedParallelCount}-${current_index}"] = {
          retry(2) {
            node(env.EFFECTIVE_RSPEC_POD_TEMPLATE) {
              container(env.EFFECTIVE_RSPEC_POD_TEMPLATE) {
                custom_stages = StagesListV3(github, latestCommitId, true)
                custom_stages.run_rspec("${rakeNamePredicted}-${predictedParallelCount}-${current_index}", randomize, seed)
              }
            }
          }
        }
      }
    }
  }
  return predictedTasks
}
