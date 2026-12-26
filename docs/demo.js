for (const button of document.querySelectorAll(".copy")) {
  button.addEventListener("click", async () => {
    try {
      await navigator.clipboard.writeText(button.previousElementSibling.textContent);
      button.textContent = "Copied";
    } catch {
      getSelection().selectAllChildren(button.previousElementSibling);
      button.textContent = "Press ⌘C";
    }
    setTimeout(() => (button.textContent = "Copy"), 2000);
  });
}

// Highlight the section being read.
const links = new Map([...document.querySelectorAll("nav a")].map((a) => [a.hash.slice(1), a]));
const spy = new IntersectionObserver((entries) => {
  for (const { isIntersecting, target } of entries) {
    if (!isIntersecting) continue;
    links.forEach((a) => a.removeAttribute("aria-current"));
    links.get(target.id).setAttribute("aria-current", "true");
  }
}, { rootMargin: "-20% 0px -70%" });
document.querySelectorAll("main section").forEach((section) => spy.observe(section));

// Replay a run of irk with made-up devices and a made-up key.
const screen = document.querySelector("#demo pre");
const wait = (ms) => new Promise((done) => setTimeout(done, ms));
const devices = [
  ["iPad", "A1:B2:C3:D4:E5:01"], ["iPhone", "A1:B2:C3:D4:E5:02"],
  ["Apple Watch", "A1:B2:C3:D4:E5:03"], ["iCloud devices…", ""],
];
const key = "fa72d49108b628e3557f991ac20e4d3c";

function list(selected, shown = devices.length) {
  const rows = devices.slice(0, shown).map(([name, address], i) => i === selected
    ? `<i>❯</i> <b>${name.padEnd(15)}</b>  <i>${address}</i>`
    : `  ${name.padEnd(15)}  ${address}`);
  screen.innerHTML = rows.join("\n") + "\n\n<span>↑↓ move   ⏎ select   q quit</span>";
}

async function play() {
  for (;;) {
    for (let i = 1; i <= devices.length; i++) { list(0, i); await wait(90); }
    await wait(1100);
    list(1);
    await wait(900);
    for (let i = 0; i <= key.length; i++) {
      const rest = [...key.slice(i)].map(() => "0123456789abcdef"[Math.random() * 16 | 0]).join("");
      screen.innerHTML = `<b>iPhone</b>   <span>IRK for Home Assistant</span>\n\n`
        + `<i class="${rest ? "" : "key"}">${key.slice(0, i)}${rest}</i>\n\n<span>⏎ copy   q quit</span>`;
      await wait(40);
    }
    await wait(3500);
  }
}
if (!matchMedia("(prefers-reduced-motion: reduce)").matches) play();
