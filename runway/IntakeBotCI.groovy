@Library('fs_jenkins_shared_library@fs_prestaging')_

pr_title = env.CHANGE_TITLE 
ticket_list = get_ticket_list_from_pr_title()
pr_no = env.CHANGE_ID

println "-=-=-=-=-===-=-=-=-=-=-=-="
println "Ticket List: $ticket_list"
println "PR: $pr_no"
println "-=-=-=-=-===-=-=-=-=-=-=-="

latest_commit_id = null
ticket_vs_subtasks_map = [:]  
ticket_details = [:]
default_org = "freshdesk"
default_repo = "itildesk"
default_base_branch = "prestaging"
github = ""
freshrelease = ""
customS3URL = null

pipeline {
    agent {
        kubernetes {
            inheritFrom 'inbound-agent'
            label 'intake-checks'
        }
    }

    options { 
        skipDefaultCheckout()
        timestamps()
        timeout(time: 30, unit: 'MINUTES')
        // Keep the 30 most recent builds and 2 days
        buildDiscarder(logRotator(numToKeepStr: '30', daysToKeepStr: '2'))
        disableConcurrentBuilds abortPrevious: true
    }

    environment {
		FRESHRELEASE_TOKEN = credentials('freshrelease_api_token')
        GITHUB_PERSONAL_TOKEN = credentials('github-personal-token')
	}

    stages{
        stage('Check for Dev Completion Status in FR Tasks'){ 
            steps {
                script {
                    github = new Github(this, null, GITHUB_PERSONAL_TOKEN, default_repo, default_org)
                    freshrelease = new Freshrelease(this, FRESHRELEASE_TOKEN)
                    latest_commit_id = github.get_latest_commit(CHANGE_BRANCH)
                    if (ticket_list == []) {
                        commentDetails = 'No Ticket IDs in PR Title. Intake Bot Failed!'
                        github.add_status(["state": "failure", "context": "Intake Bot", "description": "${commentDetails}", "target_url": "${env.RUN_DISPLAY_URL}"], latest_commit_id)
                        currentBuild.result = 'FAILURE'
                        error('Build failed in Input Validation stage. Skipping subsequent stages.')
                    }
                    else{
                        restricted_ids = [18, 19, 73, 119, 20, 305] // Open - 18, In Progress - 19, Ready for Dev - 73, On Hold - 119,Closed - 20, Blocked- 305
                        task_not_in_dev_completion = false
                        for(ticket_id in ticket_list) {
                            issue_response = freshrelease.get_issue_details(ticket_id)
                            if(restricted_ids.contains(issue_response["issue"]["status_id"])) {
                                task_not_in_dev_completion = true
                                break
                            }
                            ticket_details[ticket_id] = issue_response
                        }
                        if(task_not_in_dev_completion){
                            github.add_status(["state": "failure", "context": "Intake Bot", "description": "Task not in Dev Completed", "target_url": "${env.RUN_DISPLAY_URL}"], latest_commit_id)
                            currentBuild.result = 'FAILURE'
                            error("Build failed since Task is not in Dev Completion Status.")
                        }
                    }
                }
            }
        }
        stage('FR Subtask Creation'){
            steps{
                script{
                    github.add_status(["state": "pending", "context": "Intake Bot", "description": "Check for Intake Criteria", "target_url": "${env.RUN_DISPLAY_URL}"], latest_commit_id)
                    for(ticket_id in ticket_list) {
                        ticket_vs_subtasks_map[ticket_id] = freshrelease.get_linked_issues(ticket_id)
                        details = [
                            frTicketId: ticket_details[ticket_id]["issue"]["id"],
                            freshreleaseToken: FRESHRELEASE_TOKEN,
                            githubPersonalToken: GITHUB_PERSONAL_TOKEN,
                            prTitle: pr_title,
                            repo: default_repo,
                            baseBranch: default_base_branch,
                            subtasks: ticket_vs_subtasks_map[ticket_id],
                            ticketDetails: ticket_details[ticket_id]
                        ]
                        FrSubtaskChecker(details)
                    }
                }
            }
        }
        stage('PR Subtask Creation') {
            steps {
                script {
                    def multiple_prs_checker = []
                    for(ticket_id in ticket_list) {
                        details = [
                            prNumber: pr_no,
                            frTicketDetails: ticket_details[ticket_id],
                            freshreleaseToken: FRESHRELEASE_TOKEN,
                            githubPersonalToken: GITHUB_PERSONAL_TOKEN,
                            prTitle: pr_title,
                            repo: default_repo,
                            repo_org: default_org,
                            baseBranch: default_base_branch,
                            subtasks: ticket_vs_subtasks_map[ticket_id]
                        ]
                        def (new_subtask, multiple_prs_present) = PrSubtaskChecker(details)
                        ticket_vs_subtasks_map[ticket_id] << new_subtask
                        multiple_prs_checker << multiple_prs_present
                    }
                    if(multiple_prs_checker.contains(true)){
                        commentDetails = 'More than 1 PR with same ticket IDs found! Check Subtask for details!!'
                        github.add_status(["state": "failure", "context": "Intake Bot", "description": "${commentDetails}", "target_url": "${env.RUN_DISPLAY_URL}"], latest_commit_id)
                        currentBuild.result = 'FAILURE'
                        error('Build failed in PR Subtask Creation stage. Skipping subsequent stages.')
                    }
                }
            }
        }
        stage('PR Validation') {
            steps {
                script {
                    details = [
                        prNumber: pr_no,
                        freshreleaseToken: FRESHRELEASE_TOKEN,
                        githubPersonalToken: GITHUB_PERSONAL_TOKEN,
                        repo: default_repo,
                        repo_org: default_org,
                        commit_id: latest_commit_id,
                        subtasks: ticket_vs_subtasks_map,
                        ticketDetails: ticket_details
                    ]
                    customS3URL = IntakePrValidator(details)
                }
            }
        }
    }
    post {
        always {
            script {
                if(customS3URL)
                    currentBuild.description = "<a href='${customS3URL}'>Intake Report: #${pr_no}</a>"
            }
        }
    }
}

/**
 * Method to get the comma separated form of ticket list from the Pr title
 */
def get_ticket_list_from_pr_title() {
    ticket_list = []
    if (pr_title.toString() != 'null') {
        (pr_title =~ /FS-\d+/).each { match ->
            ticket_list.add(match) 
        }
    }
    return ticket_list
}
