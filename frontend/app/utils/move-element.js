export default function moveElement(draggableElementSelector, dragHandleSelector) {

    let element = document.querySelector(draggableElementSelector);
    let dragHandle = document.querySelector(dragHandleSelector);
    dragHandle && (dragHandle.style.cursor = 'move');

    let clientWidth = Math.max(document.documentElement.clientWidth, window.innerWidth || 0);
    let clientHeight = Math.max(document.documentElement.clientHeight, window.innerHeight || 0);

    let originalX = 0;
    let originalY = 0;
    let minLeft = 0;
    let minTop = 0;
    let maxLeft = 0;
    let maxTop = 0;

    dragHandle.addEventListener('mousedown', (e) => onMouseDown(e));
    let onMouseDown = (e) => {
      let dragHandleHeight = parseFloat(getComputedStyle(dragHandle, null).getPropertyValue('height').replace('px', ''));
      let dragHandleWidth = parseFloat(getComputedStyle(dragHandle, null).getPropertyValue('width').replace('px', ''));

      minLeft = -dragHandleWidth;
      minTop = -dragHandleHeight;
      maxLeft = clientWidth + dragHandleWidth;
      maxTop = clientHeight + dragHandleHeight;

      originalX = e.pageX;
      originalY = e.pageY;
      window.addEventListener('mousemove', onMouseMove);
      window.addEventListener('mouseup', onMouseUp);
    };

    let onMouseMove = (e) => {
      let newX = e.pageX;
      let newY = e.pageY;
      let elementLeft = parseFloat(getComputedStyle(element, null).getPropertyValue('left').replace('px', ''));
      let elementTop = parseFloat(getComputedStyle(element, null).getPropertyValue('top').replace('px', ''));
      let newComputedX = elementLeft - (originalX - newX);
      let newComputedY = elementTop - (originalY - newY);
      newComputedX > minLeft && newComputedX < maxLeft && (element.style.left = `${newComputedX}px`);
      newComputedY > minTop && newComputedY < maxTop && (element.style.top = `${newComputedY}px`);
      originalX = newX;
      originalY = newY;
    };

    let onMouseUp = () => {
      window.removeEventListener('mousemove', onMouseMove);
      window.removeEventListener('mouseup', onMouseUp);
    };
}
