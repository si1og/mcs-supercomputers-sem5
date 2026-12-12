const root = document.documentElement;
const slideWidth = 1280;
const slideHeight = 720;

function updateScales() {
  const width = root.clientWidth;
  const height = root.clientHeight;

  root.style.setProperty("--list-scale", Math.min(0.39, (width - 32) / slideWidth));
  root.style.setProperty("--full-scale", Math.min(width / slideWidth, height / slideHeight));
}

window.addEventListener("resize", updateScales);
updateScales();
