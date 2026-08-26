/**
 * 
 * @param {Object} options 
 * Here moduleType will have either alert, ticket, task etc..
 * This method is used for client side rendered reorder list page.
 */
var workflowReorderList = function (options) {
  var currentWsId = options.currentWorkspaceId;
  var moduleType = options.moduleType;
  var element = jQuery('.workflow-list-wrapper');

  // Initializing the position data for reorder list.
  var positionData = [];

  /**
   * 
   * @returns returns list of all agents for the account.
   */
  var fetchUsers = function () {
    return new Promise(function (resolve, reject) {
      privateApiAjax({
        url: API_V2_PATH + '/bootstrap/agents_groups',
        type: 'GET',
        success: function (response) {
          resolve(response.agents);
        },
        error: function (err) {
          reject(err);
        }
      }, true);
    });
  };

  /**
   * Fetch all workflows for the given module and workspace.
   */
  var fetchWorkflows = function () {
    privateApiAjax({
      url: WORKFLOW_APIS.find.replace('{module_id}', MODULE_CONSTANTS[moduleType]).replace('{workspace_id}', currentWsId),
      type: 'GET',
      success: function (workflows) {
        fetchUsers().then(function (users) {
          handleWorkflowList(workflows, users);
        });
      }
    })
  };

  /**
   * 
   * @param {Array} items
   * items will have all the workflows id and position in array of object
   * Will handle the form saving behaviour for client side rendered reorder list.
   */
  var saveCallback = function (items) {
    var positionItems = JSON.parse(items);
    var payload = {
      workflows: _.map(Object.keys(positionItems), function (item) {
        return {
          id: Number(item),
          position: positionItems[item]
        }
      })
    };
    privateApiAjax({
      url: WORKFLOW_APIS.reorder.replace('{module_id}', MODULE_CONSTANTS[moduleType]).replace('{workspace_id}', currentWsId),
      type: 'PUT',
      dataType: 'json',
      data: ItilUtil.jsonStringifyWrapper(payload),
      success: function () {
        window.location.href = ESM_UTILS.url_generator(currentWorkspace.id, '/admin/automators#' + moduleType + '_automators');
      }
    })
  }

  /**
   * 
   * @param {Array} workflows 
   * @param {Array} users 
   * Feed the required activated workflows to reorder utils function.
   */
  var handleWorkflowList = function (workflows, users) {
    element.find('.loading-box').remove();

    // Filter only the activated workflows and setting user data for each workflows.
    workflows = workflows.filter(function (workflow) {
      var user = _.find(users, function (user) {
        return user.id == workflow.last_updated_user_id;
      });
      if (user) {
        workflow.user_name = user.name;
      }
      // Here token is multiplied by 1000 as the timestamp is converted from seconds to milliseconds for passing to moment.
      var updatedAt = workflow.token * 1000;
      Object.assign(workflow, {
        updated: moment(updatedAt).format(getDateFormat('filter_format'))
      });
      if (workflow.status === WORKFLOW_STATES_ENUM.ACTIVE) {
        return true;
      }
      return false;
    });

    // Sorting the workflows based on the position.
    workflows = workflows.sort(function (aWorkflow, bWorkflow) {
      if (aWorkflow.position > bWorkflow.position) return 1;
      if (aWorkflow.position < bWorkflow.position) return -1;
      return 0;
    });

    // Assigning the postionData based on the sorted array.
    workflows.forEach(function (workflow) {
      positionData.push({ id: workflow.position, text: workflow.position + '' });
    });


    element.html(HBSUtils.getTemplate('workflows/reorder-workflow-list')({ workflows: workflows }));
    workflowReorderUtils(positionData, workflows.length, {
      saveCallback: saveCallback
    });
  }

  fetchWorkflows();
};