const fs = require('fs');
const vm = require('vm');

const html = fs.readFileSync('backend/dashboard/templates/dashboard/free_fire_check.html', 'utf8');

// Extract script content
const scriptMatch = html.match(/<script>([\s\S]*?)<\/script>/);
if (!scriptMatch) {
    console.error("No script tag found!");
    process.exit(1);
}

const scriptCode = scriptMatch[1];
console.log("Extracted script length:", scriptCode.length);

// Mock DOM environment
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
            addEventListener: () => {}
        };
    }
    return mockElements[id];
}

const sandbox = {
    document: {
        getElementById: getMockElement,
        querySelectorAll: () => [],
            addEventListener: () => {},
        querySelector: () => null,
        addEventListener: () => {}
    },
    window: {
        addEventListener: () => {},
        location: { search: '?id=1533256573' }
    },
    URLSearchParams: class {
        constructor() { this.get = (k) => k === 'id' ? '1533256573' : null; }
    },
    console: console,
    setTimeout: (fn) => fn(),
    parseInt: parseInt,
    parseFloat: parseFloat,
    // currentReportModelIndex
};

vm.createContext(sandbox);

try {
    vm.runInContext(scriptCode, sandbox);
    console.log("Script evaluated successfully with zero errors!");

    // Test FFIntelligenceEngine
    const testData = JSON.parse(fs.readFileSync('scratch/player_1533256573.json', 'utf8'));
    for (let i = 0; i < 4; i++) {
        const report = sandbox.FFIntelligenceEngine.generateComprehensiveReport(testData);
        console.log(`\nModel ${i+1} output:`);
        console.log(report.substring(0, 180).replace(/\n/g, ' ') + '...');
    }

    // Test renderPlayerProfile
    sandbox.renderPlayerProfile(testData);
    console.log("\nrenderPlayerProfile executed successfully!");
    console.log("Wishlist count text:", getMockElement('wishlistCount').innerText);
    console.log("Pass count owned text:", getMockElement('passCountOwned').innerText);
} catch (e) {
    console.error("VM Execution Error:", e);
    process.exit(1);
}
