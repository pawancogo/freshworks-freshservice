import BrowserUtils from 'freshservice/utils/browser-utils';

const addIndexToCell = (target) => {
  const closestTd = target.closest('td');
  const isFixedCell = closestTd?.classList.contains('is-fixed-left');
  if (isFixedCell) {
    closestTd.style.zIndex = '5';
    if (BrowserUtils.isCurrentBrowser('Firefox') || BrowserUtils.isCurrentBrowser('Safari')) {
      let tableElement = document.querySelector('.ember-table-overflow');
      tableElement.style.overflowX = 'hidden';
    }
  }
}

const removeIndexToCell = (target) => {
  const closestTd = target.closest('td');
  const isFixedCell = closestTd?.classList.contains('is-fixed-left');
  if (isFixedCell) {
    closestTd.style.removeProperty('z-index');
    if (BrowserUtils.isCurrentBrowser('Firefox') || BrowserUtils.isCurrentBrowser('Safari')) {
      let tableElement = document.querySelector('.ember-table-overflow');
      tableElement.style.removeProperty('overflow');
    }
  }
}

export { addIndexToCell, removeIndexToCell };
