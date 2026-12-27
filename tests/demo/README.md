# 3D demo checks

Browser tests for [`docs/demo/FNAC-28-demo.html`](../../docs/demo/FNAC-28-demo.html), run with [Playwright](https://playwright.dev). They cover the menus, long presses, simulated readings, views, both finishes, themes, the phone layout, the fallback for browsers without WebGL and the forward from the site's root address. Every test also fails if the page logs an error or makes a network request.

To run them (Node 20 or later):

```sh
cd tests/demo
npm ci
npx playwright install chromium
npm test
```

The [3D demo workflow](../../.github/workflows/demo.yml) runs them on every push to main and pull request that changes the demo or these tests.
