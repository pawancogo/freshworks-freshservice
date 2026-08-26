const DEFAULT_RANGE_MAP = [
    { min: 0, max: 24, key: 'forward' },
    { min: 25, max: 79, key: 'normal' },
    { min: 80, max: 100, key: 'backward' }
]

function getValueFromRange(number, ranges = []) {
    for (const range of ranges) {
      if (number >= range.min && number <= range.max) {
        return range.key;
      }
    }
    return 'forward';
}

function getFibonacciArray(size = 5) {
    let fib = [1, 1];
    for (let i = 2; i < size; i++) {
        fib[i] = fib[i - 1] + fib[i - 2];
    }
    return fib;
}

// period = m * fib(timePeriod), m is constant multipler
function generateFibonacciCurveFn(
    timePeriodObject = {},
    tKey = 'progress',
    checkCondition = () => true,
    nonConditionalPeriod = 1000 * 60 * 5,
    timePeriods = 5, m = 15,
    rangeMap = DEFAULT_RANGE_MAP
) {
    const forwardSecondsArray = getFibonacciArray(timePeriods).map((val) => val * m);
    const backwardSecondsArray = forwardSecondsArray.slice().reverse();
	let runCount = 0;

    if(typeof checkCondition !== 'function') {
        throw new Error('checkCondition should be a function');
    }

    return () => {
        if(checkCondition()) {
            const caseKey = getValueFromRange(timePeriodObject[tKey], rangeMap)   
            if(runCount > forwardSecondsArray.length) {
                runCount = 0;
            }
            switch(caseKey) {
                case 'forward':
                    return 1000 * forwardSecondsArray[runCount++];
                case 'backward':
                    return 1000 * backwardSecondsArray[runCount++];
                default:
                    return 1000 * 60 * 2;
            }
        }
        else {
            return nonConditionalPeriod;
        }
    }
}


export {
    generateFibonacciCurveFn
}