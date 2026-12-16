// Pages without runnable examples only need their code blocks highlighted.
import { highlightAll } from "./highlight.js";

if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", () => highlightAll());
else highlightAll();
