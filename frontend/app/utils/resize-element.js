export default function resizeElement(draggableElementSelector, resizableElementsSelector) {

    let element = document.querySelector(draggableElementSelector);
    let resizers = document.querySelectorAll(resizableElementsSelector);

    let minimumSize = 300;
    let originalWidth = 0;
    let originalHeight = 0;
    let originalX = 0;
    let originalY = 0;
    let originalMouseX = 0;
    let originalMouseY = 0;
    for (let i = 0; i < resizers.length; i++) {
      let currentResizer = resizers[i];
      currentResizer.addEventListener('mousedown', (e) => onMouseDown(e));

      let onMouseDown = (e) => {
        e.preventDefault();
        originalWidth = parseFloat(getComputedStyle(element, null).getPropertyValue('width').replace('px', ''));
        originalHeight = parseFloat(getComputedStyle(element, null).getPropertyValue('height').replace('px', ''));
        originalX = element.getBoundingClientRect().left;
        originalY = element.getBoundingClientRect().top;
        originalMouseX = e.pageX;
        originalMouseY = e.pageY;
        window.addEventListener('mousemove', resize);
        window.addEventListener('mouseup', stopResize);
      };

      let resize = (e) => {
        if (currentResizer.classList.contains('bottom-right')) {
          let width = originalWidth + (e.pageX - originalMouseX);
          let height = originalHeight + (e.pageY - originalMouseY);
          if (width > minimumSize) {
            element.style.width = `${width}px`;
          }
          if (height > minimumSize) {
            element.style.height = `${height}px`;
          }
        } else if (currentResizer.classList.contains('bottom-left')) {
          let width = originalWidth - (e.pageX - originalMouseX);
          let height = originalHeight + (e.pageY - originalMouseY);
          if (height > minimumSize) {
            element.style.height = `${height}px`;
          }
          if (width > minimumSize) {
            element.style.width = `${width}px`;
            element.style.left = `${originalX + (e.pageX - originalMouseX)}px`;
          }
        } else if (currentResizer.classList.contains('top-right')) {
          let width = originalWidth + (e.pageX - originalMouseX);
          let height = originalHeight - (e.pageY - originalMouseY);
          if (width > minimumSize) {
            element.style.width = `${width}px`;
          }
          if (height > minimumSize) {
            element.style.height = `${height}px`;
            element.style.top = `${originalY + (e.pageY - originalMouseY)}px`;
          }
        } else {
          let width = originalWidth - (e.pageX - originalMouseX);
          let height = originalHeight - (e.pageY - originalMouseY);
          if (width > minimumSize) {
            element.style.width = `${width}px`;
            element.style.left = `${originalX + (e.pageX - originalMouseX)}px`;
          }
          if (height > minimumSize) {
            element.style.height = `${height}px`;
            element.style.top = `${originalY + (e.pageY - originalMouseY)}px`;
          }
        }
      };

      let stopResize = () => {
        window.removeEventListener('mousemove', resize);
        window.removeEventListener('mouseup', stopResize);
      };
    }
}
