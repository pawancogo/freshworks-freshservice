#!/usr/bin/env groovy
@Library('fs_jenkins_shared_library@v4.3.13')_
// tot triiger
custom_stages = null
container_with_specs = null
// List of container names that should be randomized, loaded from randomized_containers.yml
// This provides centralized control over which test containers use random execution order
randomized_containers_list = []
syntaxErrorCheck = false
isDuplicateSpecs = false
pipeline {
  agent none
  options {
    skipDefaultCheckout()
    timestamps()
    timeout(time: 180, unit: 'MINUTES')
    buildDiscarder(logRotator(numToKeepStr: '60', daysToKeepStr: '5', artifactNumToKeepStr: '10'))
  }
  environment {
    GEM_CONTRIBSYS_KEY = credentials('GEM_CONTRIBSYS_KEY')
    EFFECTIVE_RSPEC_POD_TEMPLATE = 'itildesk-rspec-v3-4-2-arm'
  }
  parameters {
    string(name: 'BRANCH', defaultValue: 'prestaging', description: '')
    string(name: 'OPTIONAL_LABEL', defaultValue: '', description: 'Optional label for this build (shown in build title, e.g. #123 - Label)')
    string(name: 'EMAIL_TO', defaultValue: 'velbharathi.anbazhagan@freshworks.com', description: '')
    booleanParam(name: 'ASSET_PRECOMPILE', defaultValue: false, description: 'Enable if public/assets changes in your branch')
    booleanParam(name: 'CONSOLE_LOG', defaultValue: false, description: 'Enable to debug the console output')
    booleanParam(name: 'SKIP_MOCK_FORMSERV', defaultValue: false, description: '')
    booleanParam(name: 'CRYSTALBALL_MAP_GENERATE', defaultValue: false, description: 'Enable to generate map from crystalball')
    booleanParam(name: 'ENABLE_RERUN', defaultValue: true, description: 'Enable to automatically rerun failed specs')
    booleanParam(name: 'ENABLE_RANDOMISATION_FOR_SAFE_CONTAINERS', defaultValue: true, description: 'Enable to randomise safe containers')
    booleanParam(name: 'ENABLE_GROUPED_ERROR_REPORT', defaultValue: false, description: 'Enable to generate grouped error report by container and file')
    booleanParam(name: 'ENABLE_AUTO_TRACKING', defaultValue: true, description: 'Enable build-time auto assignment of new specs and use frozen_containers_with_specs.yml. When ENABLE_AUTO_TRACKING_INTEGRATION_SPECS_ONLY is also on, only integration specs are auto-assigned.')
    booleanParam(name: 'ENABLE_AUTO_TRACKING_INTEGRATION_SPECS_ONLY', defaultValue: true, description: 'Requires ENABLE_AUTO_TRACKING. Rebuilds the frozen baseline from containers_with_specs.yml (minus integration_spec_group) so that only integration specs are auto-assigned. Unit and regular specs must be mapped in containers_with_specs.yml by developers.')
    booleanParam(name: 'ENABLE_BETWEEN_FILE_LEAK_DETECTION', defaultValue: true, description: 'Enable to detect between-file state leaks in randomized containers')
    booleanParam(name: 'ENABLE_PARALLEL_TESTS_BUILD', defaultValue: false, description: 'Enable parallel_tests gem for intra-pod parallelism (requires parallel_tests_workers in containers_with_specs.yml)')
    string(name: 'OVERRIDE_PARALLEL_WORKERS', defaultValue: '', description: 'Optional integer (e.g. "2" for all containers) or JSON map (e.g. {"components_csat": 4}) to override parallel_tests_workers from YAML. Ignored for unit_spec_group.')
    booleanParam(name: 'DISABLE_COVERAGE', defaultValue: false, description: 'Globally disable SimpleCov coverage reporting for this build')
    booleanParam(name: 'ENABLE_CI_BOOTSTRAP_SNAPSHOT', defaultValue: true, description: 'When enabled, create one bootstrap snapshot in syntax stage and let each pod restore with fallback.')
    string(name: 'RSPEC_POD_TEMPLATE', defaultValue: 'itildesk-rspec-v3-4-2-arm-jemalloc', description: 'Kubernetes pod template for RSpec execution')
    string(name: 'RSPEC_SEEDS', defaultValue: '', description: 'Optional JSON map of container-name to seed for reproducible random order. Keys are container names from containers_with_specs.yml e.g. {"integration_spec_group":"12345","components_change":"67890"}. For parallel containers use container-index to target a specific split: {"components_support-0":"11111"}')
    booleanParam(name: 'ENABLE_WITHIN_FILE_ORDER_CHECK', defaultValue: true, description: 'Enable to run within-file order check for changed spec files only')
    string(name: 'CHANGE_TARGET', defaultValue: 'prestaging', description: 'Base branch for diff when running within-file order check (e.g. prestaging)')
    string(name: 'WITHIN_FILE_RANDOM_RUNS', defaultValue: '5', description: 'Number of random seed runs for within-file order check. Files >60s get reduced to 3; files >120s are skipped entirely.')
  }
  stages {
    stage('Initialize') {
      steps {
        script {
          // Restrict the jemalloc pod template to parallel_tests runs; keep the
          // regular arm pod as the default so nightly prestaging builds continue
          // to run on the image that is actively refreshed.
          env.EFFECTIVE_RSPEC_POD_TEMPLATE = params.ENABLE_PARALLEL_TESTS_BUILD ?
            (params.RSPEC_POD_TEMPLATE?.trim() ?: 'itildesk-rspec-v3-4-2-arm-jemalloc') :
            'itildesk-rspec-v3-4-2-arm'
          // set the build display title: #123 - Label if label given, else #123
          def labelPart = params.OPTIONAL_LABEL?.trim() ? " - ${params.OPTIONAL_LABEL.trim()}" : ''
          currentBuild.displayName = "#${currentBuild.number}${labelPart}"
          // set the build description
          currentBuild.description = "<a href='https://github.com/freshdesk/itildesk/tree/${params.BRANCH}' target='_blank'>${params.BRANCH}</a><br>"
        }
      }
    }
    stage('Syntax error check') {
      agent {
        kubernetes {
          inheritFrom env.EFFECTIVE_RSPEC_POD_TEMPLATE
          defaultContainer env.EFFECTIVE_RSPEC_POD_TEMPLATE
          label env.EFFECTIVE_RSPEC_POD_TEMPLATE
        }
      }
      steps {
        script {
          cleanWs()
          custom_stages = StagesListV3()
          def checkoutBranch = (env.BRANCH ?: 'prestaging').toString()
          itildeskEnvSetupV3.sshSetup()
          itildeskEnvSetupV3.gitCheckout(checkoutBranch)

          sh """#!/bin/bash
            cd /home/jenkins/itildesk
            source /etc/profile.d/rvm.sh
            if [[ "\$(git diff origin/prestaging... --name-only)" =~ "Gemfile" ]]; then
              echo "Gemfile changed, clearing bundler git cache"
              rm -rf /usr/local/rvm/gems/ruby-3.4.2@itildesk/cache/bundler/git/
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
                PrepareDbSnapshotV3(branch: params.BRANCH.toString())
              } catch (Exception e) {
                echo "WARNING: bootstrap snapshot prepare failed. Pods will use fallback db:bootstrap. Error: ${e.message}"
              }
            }
          }
          parallel checks
          if (syntaxErrorCheck) {
            error("Syntax error found in the code. Please fix it before proceeding with the tests. File has attached to the build.")
          }
          if (isDuplicateSpecs) {
            error("Duplicate specs found. Please fix it before proceeding with the tests. File has attached to the build.")
          }
        }
      }
    }
    stage('Asset precompile') {
      when {
        beforeAgent true
        expression {
          params.ASSET_PRECOMPILE == true
        }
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
          cleanWs()
          custom_stages = StagesListV3()
          custom_stages.asset_precompile()
        }
      }
    }
    stage('Get rakes') {
      agent {
        kubernetes {
            inheritFrom env.EFFECTIVE_RSPEC_POD_TEMPLATE
            defaultContainer env.EFFECTIVE_RSPEC_POD_TEMPLATE
            label env.EFFECTIVE_RSPEC_POD_TEMPLATE
        }
      }
      steps {
        script {
          cleanWs()
          // Use shared-library gitCheckout so the pod's local branch is fast-forwarded
          // to origin (via `git pull`). The previous inline `git fetch + git checkout`
          // did not fast-forward, which caused stale `containers_with_specs.yml` to be
          // read on pod images that pre-bake a local `prestaging` branch.
          itildeskEnvSetupV3.sshSetup()
          itildeskEnvSetupV3.gitCheckout(params.BRANCH.toString())

          def containersConfigFile = 'containers_with_specs.yml'
          if (params.ENABLE_AUTO_TRACKING) {
            custom_stages = StagesListV3()
            if (params.ENABLE_AUTO_TRACKING_INTEGRATION_SPECS_ONLY) {
              custom_stages.prepareIntegrationAutoTrackBaseline()
            }
            custom_stages.downloadExecutionTimeReportAndStash()
            custom_stages.autoAssignNewSpecs()
            containersConfigFile = 'frozen_containers_with_specs.yml'
          }

          sh """#!/bin/bash
            source /etc/profile.d/rvm.sh
            cd /home/jenkins/itildesk
            cp spec/${containersConfigFile} $WORKSPACE/${containersConfigFile}
            if [ -f spec/randomized_containers.yml ]; then
              cp spec/randomized_containers.yml $WORKSPACE
            fi
          """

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
              branch: params.BRANCH.toString(),
              changeTarget: changeTarget,
              baselineFile: 'itildesk_slow_specs_baseline_snapshot.json',
              stashName: 'changed_specs_for_ordercheck'
            )
          }

          container_with_specs = readYaml file: containersConfigFile
          
          // Load randomized containers configuration
          try {
            if (params.ENABLE_RANDOMISATION_FOR_SAFE_CONTAINERS && fileExists('randomized_containers.yml')) {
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
        }
      }
    }
    stage('Execute Tests') {
      parallel {
        stage('Run rakes') {
          steps {
            script {
              def rakeNames = container_with_specs.keySet() as List
              rakeNames = rakeNames.findAll { it != 'unit_spec_group' && !it.startsWith('exclude_') && !it.startsWith('excluded_') }
              def tasks = [:]
              
              // Parse RSPEC_SEEDS parameter into a map for per-container seed support
              // Keys are container names from containers_with_specs.yml (e.g. "integration_spec_group")
              // or container-splitIndex for parallel containers (e.g. "components_support-0")
              def seedMap = [:]
              if (params.RSPEC_SEEDS?.trim()) {
                try {
                  seedMap = readJSON text: params.RSPEC_SEEDS
                  echo "ℹ Loaded seed map with ${seedMap.size()} entries: ${seedMap.keySet().join(', ')}"
                } catch (Exception e) {
                  echo "⚠ Warning: Failed to parse RSPEC_SEEDS JSON: ${e.message}. No seeds will be applied."
                }
              }
              
              // Validate randomized_containers_list against actual containers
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
                int parallel_tests_workers = 0  // 0 = disabled, >0 = run N parallel_tests workers per pod
                boolean randomize = false  // Default to false
                
                if(container_with_specs[rakeName].containsKey('parallel_count')) {
                  parallel_count = container_with_specs[rakeName]['parallel_count']
                }

                // parallel_tests_workers: run N worker processes within each pod
                // Composes with parallel_count: parallel_count pods × parallel_tests_workers processes per pod
                // Example: parallel_count=2 + parallel_tests_workers=4 → 2 pods, each running 4 workers = 8 total
                if(container_with_specs[rakeName].containsKey('parallel_tests_workers')) {
                  parallel_tests_workers = container_with_specs[rakeName]['parallel_tests_workers']
                }

                // Apply override if provided, but skip unit_spec_group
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

                // Check if container should be randomized
                if((params.ENABLE_RANDOMISATION_FOR_SAFE_CONTAINERS && valid_randomized_containers.contains(rakeName)) || leakDetectionContainerPrefixes.any { rakeName.contains(it) }) {
                  randomize = true
                  echo "ℹ Container '${rakeName}' will be randomized"
                }

                for(int i=0; i < parallel_count; i++) {
                  Integer current_index = i
                  // Look up seed: most specific key (rakeName-splitIndex) wins, then fall back to container name
                  def seed = findSeedForTask(seedMap, rakeName, current_index)

                  // Use parallel build only when param is on AND container has parallel_tests_workers; else normal build_itildesk
              boolean useParallelBuild = params.ENABLE_PARALLEL_TESTS_BUILD && parallel_tests_workers > 0
              if (parallel_tests_workers > 0 && !params.ENABLE_PARALLEL_TESTS_BUILD) {
                echo "ℹ Container '${rakeName}' pod ${current_index}: ENABLE_PARALLEL_TESTS_BUILD is off, using single-process build_itildesk"
              }
              if(useParallelBuild) {
                    // parallel_tests mode: each pod splits files via NO_PARALLEL/CURRENT_NODE,
                    // then runs its share with N parallel_tests worker processes
                    def taskLabel = parallel_count > 1 ?
                      "${rakeName}-${parallel_count}-${current_index}-${parallel_tests_workers}w" :
                      "${rakeName}-${parallel_tests_workers}w"
                    echo "ℹ Container '${rakeName}' pod ${current_index}: parallel_tests with ${parallel_tests_workers} workers"
                    tasks[taskLabel] = {
                      retry(2) {
                        node(env.EFFECTIVE_RSPEC_POD_TEMPLATE) {
                          container(env.EFFECTIVE_RSPEC_POD_TEMPLATE) {
                            custom_stages = StagesListV3()
                            custom_stages.run_rspec_parallel("${rakeName}-${parallel_count}-${current_index}", parallel_tests_workers, randomize, seed)
                          }
                        }
                      }
                    }
                  } else {
                    // Legacy: run specs in a single process per pod using NO_PARALLEL/CURRENT_NODE
                    tasks["${rakeName}-${parallel_count}-${current_index}"] = {
                      retry(2) {
                        node(env.EFFECTIVE_RSPEC_POD_TEMPLATE) {
                          container(env.EFFECTIVE_RSPEC_POD_TEMPLATE) {
                            custom_stages = StagesListV3()
                            custom_stages.run_rspec("${rakeName}-${parallel_count}-${current_index}", randomize, seed)
                            if (randomize && params.ENABLE_BETWEEN_FILE_LEAK_DETECTION) {
                              try {
                                def leakDetector = BetweenFileLeakDetection()
                                leakDetector.detect_for_completed_container(
                                  branch: params.BRANCH.toString(),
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
              tasks["spec:unit"] = {
                node(env.EFFECTIVE_RSPEC_POD_TEMPLATE) {
                  container(env.EFFECTIVE_RSPEC_POD_TEMPLATE) {
                    custom_stages = StagesListV3()
                    custom_stages.run_unit("spec:unit")
                  }
                }
              }
              parallel tasks
            }
          }
        }
        stage('Within-file Order Dependency Check') {
          when {
            beforeAgent true
            expression { params.ENABLE_WITHIN_FILE_ORDER_CHECK == true }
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
                  branch: params.BRANCH.toString(),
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
        }
      }
      stages {
        stage('Find new errors') {
            steps {
                script {
                    cleanWs()
                    custom_stages = StagesListV3()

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

                    def phase1 = [:]
                    phase1['Find new errors'] = {
                        custom_stages.findNewErrors()
                    }
                    if (params.BRANCH == 'prestaging') {
                        phase1['Gemfile Memory Leak'] = {
                            custom_stages.runGemfileMemoryLeak()
                        }
                    }
                    parallel phase1
                }
            }
        }
        stage('Analysis') {
            steps {
                script {
                    def phase2 = [:]
                    if (params.CRYSTALBALL_MAP_GENERATE == true) {
                        phase2['Crystalball Map Generate'] = {
                            custom_stages.pushCrystalballMap()
                        }
                    }
                    phase2['Merge coverage'] = {
                        custom_stages.mergeRspecCoverage()
                    }
                    phase2['Generate Execution Time Report'] = {
                        custom_stages.generateExecutionTimeReport('json_reports', env.WORKSPACE)
                    }
                    parallel phase2
                }
            }
        }
        stage('Send report') {
            steps {
                script {
                    retry(2) {
                        custom_stages.sendReport()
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
