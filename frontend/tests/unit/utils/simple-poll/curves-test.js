import { module, test } from 'qunit';
import { generateFibonacciCurveFn } from 'freshservice/utils/simple-poll/curves';

const RANGE_MAP = [
    { min: 0, max: 24, key: 'forward' },
    { min: 25, max: 79, key: 'normal' },
    { min: 80, max: 100, key: 'backward' }
]

module('Unit | Utility | simple-poll/curves', function() {

    test('gives out expected values for given input values less than 25', function (assert) {
        assert.expect(6);
        const timePeriods = 6;
        const m = 15;
        const expectedResults = [1, 1, 2, 3, 5, 8].map((v) => v * m * 1000);
        
        const timePeriodObject = {
            progress: 0,
            status: 'IN_PROGRESS'
        };

        const curveFn = generateFibonacciCurveFn(
            timePeriodObject,
            'progress',
            () => timePeriodObject.status === 'IN_PROGRESS',
            1000 * 60 * 5,
            timePeriods,
            m,
            RANGE_MAP
        );

        for(let i=0; i<6; i++) {
            timePeriodObject.progress = Math.floor(Math.random() * 24);
            assert.equal(curveFn(), expectedResults[i], `Result is as expected and ${expectedResults[i]}`);
        }
    })

    test('gives out expected values for range 80 to 100', function (assert) {
        assert.expect(6);
        const timePeriods = 6;
        const m = 15;
        const expectedResults = [1, 1, 2, 3, 5, 8].reverse().map((v) => v * m * 1000);
        
        const timePeriodObject = {
            progress: 80,
            status: 'IN_PROGRESS'
        };

        const curveFn = generateFibonacciCurveFn(
            timePeriodObject,
            'progress',
            () => timePeriodObject.status === 'IN_PROGRESS',
            1000 * 60 * 5,
            timePeriods,
            m,
            RANGE_MAP
        );

        for(let i=0; i<6; i++) {
            timePeriodObject.progress = Math.floor(Math.random() * 20 + 80);
            assert.equal(curveFn(), expectedResults[i], `Result is as expected and ${expectedResults[i]}`);
        }
    })

    test('gives out expected values for range 25 to 79', function (assert) {
        assert.expect(6);
        const timePeriods = 6;
        const m = 15;
        const expectedResults = [8, 8, 8, 8, 8, 8].map((v) => v * m * 1000);
        
        const timePeriodObject = {
            progress: 25,
            status: 'IN_PROGRESS'
        };

        const curveFn = generateFibonacciCurveFn(
            timePeriodObject,
            'progress',
            () => timePeriodObject.status === 'IN_PROGRESS',
            1000 * 60 * 5,
            timePeriods,
            m,
            RANGE_MAP
        );

        for(let i=0; i<6; i++) {
            timePeriodObject.progress = Math.floor(Math.random() * 55 + 25);
            assert.equal(curveFn(), expectedResults[i], `Result is as expected and ${expectedResults[i]}`);
        }
    });

    test('if check condition is not an function throws error', function (assert) {
        assert.expect(1);
        const timePeriods = 6;
        const m = 15;
        
        const timePeriodObject = {
            progress: 25,
            status: 'IN_PROGRESS'
        };

        assert.throws(() => {
            generateFibonacciCurveFn(
                timePeriodObject,
                'progress',
                'not a function',
                1000 * 60 * 5,
                timePeriods,
                m,
                RANGE_MAP
            );
        }, 'checkCondition should be a function');
    });

    test('if check condition is falsy return nonConditionalPeriod', function (assert) {
        assert.expect(6);
        const timePeriods = 6;
        const m = 15;
        const nonConditionalPeriod = 1000 * 60 * 5;
        const expectedResults = Array.from({length: 6}, () => nonConditionalPeriod);

        const timePeriodObject = {
            progress: 25,
            status: 'SCHEDULED'
        };

        const curveFn = generateFibonacciCurveFn(
            timePeriodObject,
            'progress',
            () => timePeriodObject.status === 'IN_PROGRESS',
            nonConditionalPeriod,
            timePeriods,
            m,
            RANGE_MAP
        );

        for(let i=0; i<6; i++) {
            assert.equal(curveFn(), expectedResults[i], `Result is as expected and ${expectedResults[i]}`);
        }
    });
});