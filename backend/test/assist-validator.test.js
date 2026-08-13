const test = require('node:test');
const assert = require('node:assert/strict');
const { schemas } = require('../middleware/validators');

const item = (slot, itemId) => ({
    slot,
    itemId,
    type: 'Shirt',
    color: 'Blue',
    material: 'Cotton',
    style: 'Casual',
    fit: 'Regular',
});

const topId = '11111111-1111-4111-8111-111111111111';
const bottomId = '22222222-2222-4222-8222-222222222222';

test('suggest_next requires a target slot', () => {
    const { error } = schemas.assistOutfit.validate({
        action: 'suggest_next',
        targetSlot: null,
        occasion: 'Casual',
        timeOfDay: 'Morning',
        canvas: [],
        candidates: [item('upperBody', topId)],
    });
    assert.ok(error);
});

test('complete accepts bounded stable-ID candidate lists', () => {
    const { error } = schemas.assistOutfit.validate({
        action: 'complete',
        targetSlot: null,
        occasion: 'Casual',
        timeOfDay: 'Morning',
        canvas: [],
        candidates: [
            item('upperBody', topId),
            item('lowerBody', bottomId),
        ],
    });
    assert.equal(error, undefined);
});

test('explain permits no candidates and rejects item IDs that are not UUIDs', () => {
    const valid = schemas.assistOutfit.validate({
        action: 'explain',
        targetSlot: null,
        occasion: 'Casual',
        timeOfDay: 'Morning',
        canvas: [],
        candidates: [],
    });
    assert.equal(valid.error, undefined);

    const invalid = schemas.assistOutfit.validate({
        action: 'swap',
        targetSlot: 'upperBody',
        occasion: 'Casual',
        timeOfDay: 'Morning',
        canvas: [item('upperBody', topId)],
        candidates: [item('upperBody', 'item_0')],
    });
    assert.ok(invalid.error);
});
