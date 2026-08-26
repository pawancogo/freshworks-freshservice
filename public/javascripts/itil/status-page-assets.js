// isStatusPageComponentAssociated method will return true if the selected assets/asset is associated with the Statua page services
// else method will return false.

isStatusPageComponentAssociated = function (
  selectedAssets,
  allAssets,
  assetWorkspaceID,
  isStatuePageFeatureEnabled
) {
  if(!isStatuePageFeatureEnabled) {
    return Promise.resolve(false);
  }
  workspaceIds = [];
  if (allAssets && selectedAssets) {
    allAssets.forEach((asset) => {
      if (selectedAssets.includes(asset.id.toString())) {
        workspace = asset.workspace;
        try {
          var data = JSON.parse(workspace);
          var idValue = data.id;
          if (!workspaceIds.includes(idValue)) {
            workspaceIds.push(idValue);
          }
        } catch (error) {
          console.log(error);
        }
      }
    });
  } else if (!allAssets && assetWorkspaceID) {
    workspaceIds.push(assetWorkspaceID);
  }
  var statusPagePromises = [];
  workspaceIds.forEach((workspace) => {
    if (assetWorkspaceID != workspace || !allAssets) {
      statusPagePromises.push(getStatusPages(workspace));
    }
  });

  return Promise.allSettled(statusPagePromises)
    .then((statusPages) => {
      var serviceComponentsPromises = [];
      statusPages.forEach((statusPage) => {
        var isPromisefullfilled =
          statusPage["status"] && statusPage["status"] == "fulfilled";
        var haveStatusPage =
          statusPage["value"] &&
          statusPage["value"]["status_pages"] &&
          statusPage["value"]["status_pages"][0] &&
          statusPage["value"]["status_pages"][0]["id"];

        if (isPromisefullfilled && haveStatusPage) {
          serviceComponentsPromises.push(
            getServiceComponents(statusPage["value"]["status_pages"][0]["id"])
          );
        }
      });
      return Promise.allSettled(serviceComponentsPromises).then(
        (serviceComponentsPromisesResponses) => {
          return serviceComponentsPromisesResponses.some(
            (serviceComponents) => {
              let serviceComponent =
                serviceComponents &&
                serviceComponents.value &&
                serviceComponents.value.service_components;
              return isAssetAssociatedWithStatusPage(
                serviceComponent,
                selectedAssets
              );
            }
          );
        }
      );
    })
    .then((isAssociated) => {
      return isAssociated;
    });
};

getStatusPages = function (workspaceId) {
  statusPage = API_V2_PATH + "/ws/" + workspaceId + "/status-pages";
  return privateApiAjax({
    url: statusPage,
    type: "GET",
    contentType: "application/json",
    error: function (error) {
      console.log(error);
    },
  });
};

getServiceComponents = function (statusPageId) {
  serviceComponents = API_V2_PATH + "/status/pages/" + statusPageId + "/service-components";
  return privateApiAjax({
    url: serviceComponents,
    type: "GET",
    contentType: "application/json",
    error: function (error) {
      console.log(error);
    },
  });
};

isAssetAssociatedWithStatusPage = function (serviceComponents, assetIds) {
  return serviceComponents && serviceComponents.some((service) => {
    var assetWithExternalDisplayID =
      service.settings &&
      service.settings.external_display_id &&
      assetIds.includes(service.settings.external_display_id.toString());

      if ( assetWithExternalDisplayID ) {
        return true;
      }

      if (service.components && service.components.length > 0) {
        if (isAssetAssociatedWithStatusPage(service.components, assetIds)) {
          return true;
        }
      }
    return false;
  });
}
