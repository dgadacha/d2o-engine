// M0 spike script. Plain JavaScript: the TypeScript pipeline arrives with M2.
// `spin` is called every frame and returns the model angle in radians.
function spin(time) {
  return time * 1.5;
}

log("spike script loaded");
