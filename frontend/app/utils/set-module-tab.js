/*
setModuleTab: Method used for ember to ember transition setting active tab status
*/

function setActiveClassForNav(link) {
  if(link && !(link.parentElement?.classList.contains('ember-breadcrumbs') || link.parentElement?.classList.contains('mkp-pjax-anchor-container'))) { //Second condition to ignore change for breadcrumb and marketplace app links
    document.querySelector('ul.header-tabs li.active')?.classList.remove('active');
    if(link.parentElement.parentElement?.classList.contains('dropdown-menu')) {
      link.closest('.new_nav_li')?.classList.remove('hover-cls');
      link.closest('.new_nav_li')?.classList.add('active');
    } else {
      link.parentNode?.classList.remove('hover-cls');
      link.parentNode?.classList.add('active');
    }
    document.querySelectorAll('ul.header-tabs [role="menuitem"][aria-current="true"]').forEach(function(elem) {
      elem.setAttribute('aria-current', false);
    });
    link.setAttribute('aria-current', true);
  }
}

function isModuleTabPresent(targetName) {
  let key, value;
  const modules = { // Nav bar focus ember modules will be added here
    'releases'     : 'releases.',
    'problems'     : 'problems.',
    'changes'      : 'changes.',
    'services'     : 'services.',
    'dashboard'    : 'dashboard.',
    'alerts'       : 'alerts.',
    'cloud_assets' : 'cloud-assets.',
    'freddy'       : 'freddy',
    'solutions' : 'solutions.',
    'knowledge-insights' : 'knowledge-insights.',
    'onboarding_requests'   : 'employees.onboarding',
    'offboarding_requests'  : 'employees.offboarding',
    'journey_requests' : 'journeys.requests',
    'journey_activities' : 'journeys.activities',
    'post_incident_report' : 'post-incident-reports',
    'tasks'        : 'tasks.',
  }

  for ([key, value] of Object.entries(modules)) {
    if(targetName.startsWith(value)) {
      return key;
    }
  }

  return null;
}

function setModuleTab(targetName) {
  let targetLink;

  if(targetName && (targetName.indexOf('tickets.view') != -1) || (targetName.indexOf('tickets.new') != -1) || (targetName.indexOf('catalog.request-items') != -1) || (targetName.indexOf('tickets.show.index') != -1)) {

    targetLink = document.querySelectorAll("[data-tab-name='tickets']");
    setActiveClassForNav(targetLink[0]?.children[0]);

    //Setting active class for both expanded & collapsed menus
    setActiveClassForNav(targetLink[1]?.children[0]);
    targetLink = targetLink[1];
    //setting active class for corresponding expanded submenu
    document.querySelector('#tickets-menu-with-kanban-in-expanded-view li[data-tab-name="tickets"]')?.classList.add('active');
  } else {
    let moduleName = isModuleTabPresent(targetName);
    if(targetName && moduleName) {
      targetLink = document.querySelectorAll(`[data-tab-name=${moduleName}]`);
      setActiveClassForNav(targetLink[0]?.children[0]);
      targetLink = targetLink[0]
    }
  }

  if(targetLink) {
    window.selected_tab = targetLink;
    window.selected_tab?.classList.add('active');
  }

}

function removeActiveClassFromTopNav() {
	document.querySelector('.top_nav_new_dropdown .grid_cell.active')?.classList.remove('active');
}

export {
  setModuleTab, removeActiveClassFromTopNav
}
