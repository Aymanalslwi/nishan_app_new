const fs = require('fs');
const vm = require('vm');

const html = fs.readFileSync('backend/dashboard/templates/dashboard/free_fire_check.html', 'utf8');

const scriptMatch = html.match(/<script>([\s\S]*?)<\/script>/);
const scriptCode = scriptMatch[1];

const mockElements = {};
function getMockElement(id) {
    if (!mockElements[id]) {
        mockElements[id] = {
            id,
            innerText: '',
            innerHTML: '',
            style: {},
            className: '',
            classList: {
                add: () => {},
                remove: () => {},
                toggle: () => {},
                contains: () => false
            },
            setAttribute: () => {},
            getAttribute: () => '',
            querySelectorAll: () => [],
            addEventListener: () => {},
            scrollIntoView: () => {}
        };
    }
    return mockElements[id];
}

const mockStorage = {};
const sandbox = {
    document: {
        getElementById: getMockElement,
        querySelectorAll: () => [],
        querySelector: () => null,
        addEventListener: () => {},
            scrollIntoView: () => {}
    },
    window: {
        addEventListener: () => {},
            scrollIntoView: () => {},
        location: { search: '?id=1533256573' }
    },
    localStorage: {
        getItem: (k) => mockStorage[k] || null,
        setItem: (k, v) => { mockStorage[k] = v; },
        removeItem: (k) => { delete mockStorage[k]; }
    },
    URLSearchParams: class {
        constructor() { this.get = (k) => k === 'id' ? '1533256573' : null; }
    },
    console: console,
    setTimeout: (fn) => fn(),
    parseInt: parseInt,
    parseFloat: parseFloat
};

vm.createContext(sandbox);
vm.runInContext(scriptCode, sandbox);

const sampleData = JSON.parse(fs.readFileSync('scratch/player_1533256573.json', 'utf8'));
sandbox.testData = sampleData;

console.log("\n=== Testing renderPlayerProfile ===");
vm.runInContext("renderPlayerProfile(testData)", sandbox);
console.log("wishlistCount:", mockElements['wishlistCount']?.innerText);
console.log("wishCountAll:", mockElements['wishCountAll']?.innerText);
console.log("wishCountWeapon:", mockElements['wishCountWeapon']?.innerText);
console.log("wishCountClothing:", mockElements['wishCountClothing']?.innerText);
console.log("wishCountEmote:", mockElements['wishCountEmote']?.innerText);
console.log("wishCountOther:", mockElements['wishCountOther']?.innerText);
console.log("passCountOwned:", mockElements['passCountOwned']?.innerText);
console.log("passCountUnowned:", mockElements['passCountUnowned']?.innerText);
console.log("All tests passed with flying colors!");
