/* Shared UI helpers for the admin portal. Loaded on every page by base.html. */
(function () {
    const ICONS = { success: "✓", error: "✕", warning: "⚠", info: "ℹ" };

    function container() {
        let el = document.getElementById("toastContainer");
        if (!el) {
            el = document.createElement("div");
            el.id = "toastContainer";
            el.className = "toast-container";
            el.setAttribute("aria-live", "polite");
            document.body.appendChild(el);
        }
        return el;
    }

    /** Show a small notification instead of a blocking alert(). */
    window.showToast = function (message, type, duration) {
        type = type || "info";
        duration = duration || 3500;

        const toast = document.createElement("div");
        toast.className = "toast " + type;
        toast.setAttribute("role", "status");

        const icon = document.createElement("span");
        icon.textContent = ICONS[type] || ICONS.info;

        const text = document.createElement("span");
        text.textContent = message;

        toast.appendChild(icon);
        toast.appendChild(text);
        container().appendChild(toast);

        window.setTimeout(function () {
            toast.classList.add("hide");
            window.setTimeout(function () {
                toast.remove();
            }, 300);
        }, duration);

        return toast;
    };

    window.toastSuccess = function (message) {
        return window.showToast(message, "success");
    };

    window.toastError = function (message) {
        return window.showToast(message, "error", 5000);
    };

    window.toastInfo = function (message) {
        return window.showToast(message, "info");
    };

    /** Escape text before putting it into HTML. */
    window.escapeHtml = function (value) {
        const div = document.createElement("div");
        div.textContent = value == null ? "" : String(value);
        return div.innerHTML;
    };

    /**
     * Filter a table's rows as the user types in a search box.
     * Columns marked with data-search="false" are ignored.
     */
    window.bindTableSearch = function (inputSelector, tableSelector) {
        const input = typeof inputSelector === "string"
            ? document.querySelector(inputSelector)
            : inputSelector;
        const table = typeof tableSelector === "string"
            ? document.querySelector(tableSelector)
            : tableSelector;

        if (!input || !table) return;

        input.addEventListener("input", function () {
            const query = input.value.trim().toLowerCase();
            const rows = table.querySelectorAll("tbody tr");

            rows.forEach(function (row) {
                if (row.dataset.searchRow === "static") return;

                let text = "";
                row.querySelectorAll("td").forEach(function (cell, index) {
                    const header = table.querySelectorAll("thead th")[index];
                    if (header && header.dataset.search === "false") return;
                    text += " " + cell.textContent;
                });

                row.style.display = text.toLowerCase().indexOf(query) === -1 ? "none" : "";
            });
        });
    };

    /** Toggle empty-state messages when a table has no visible rows. */
    window.showTableEmpty = function (tableSelector, message) {
        const table = typeof tableSelector === "string"
            ? document.querySelector(tableSelector)
            : tableSelector;
        if (!table) return;

        const wrap = table.closest(".table-wrap") || table.parentElement;
        let empty = wrap.querySelector(".empty-state.table-empty");

        if (!empty) {
            empty = document.createElement("div");
            empty.className = "empty-state table-empty";
            empty.innerHTML = '<span class="icon">🔍</span><strong></strong>';
            wrap.appendChild(empty);
        }

        empty.querySelector("strong").textContent = message || "No matching records.";
        empty.style.display = "";
        table.style.display = "none";
    };

    window.hideTableEmpty = function (tableSelector) {
        const table = typeof tableSelector === "string"
            ? document.querySelector(tableSelector)
            : tableSelector;
        if (!table) return;

        const wrap = table.closest(".table-wrap") || table.parentElement;
        const empty = wrap && wrap.querySelector(".empty-state.table-empty");
        if (empty) empty.style.display = "none";
        table.style.display = "";
    };
})();
