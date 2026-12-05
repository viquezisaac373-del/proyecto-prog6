// HU33: interfaz modal de ventas. Las validaciones y transacciones se ejecutan en el servidor.
(() => {
    "use strict";
    const raiz = document.querySelector("[data-ventas-panel]");
    if (!raiz || !window.bootstrap) return;

    const nuevaModal = document.getElementById("ventasNuevaModal");
    const detalleModal = document.getElementById("ventasDetalleModal");
    const detalleContenido = document.getElementById("ventasDetalleContenido");
    const catalogoModal = document.getElementById("ventasCatalogoModal");
    const formularioNueva = document.getElementById("formNuevaVentaPanel");
    const formatoCRC = new Intl.NumberFormat("es-CR", {
        style: "currency", currency: "CRC", minimumFractionDigits: 2, maximumFractionDigits: 2
    });
    let hayCambios = false;

    const aviso = (elemento, mensaje, tipo = "danger") => {
        if (!elemento) return;
        elemento.textContent = mensaje;
        elemento.classList.remove("d-none", "alert-danger", "alert-success", "alert-warning");
        elemento.classList.add("alert-" + tipo);
    };

    const ocultarAviso = elemento => {
        if (elemento) elemento.classList.add("d-none");
    };

    async function enviarFormulario(formulario) {
        const respuesta = await fetch(formulario.action, {
            method: "POST",
            credentials: "same-origin",
            headers: { "X-Requested-With": "XMLHttpRequest" },
            body: new FormData(formulario)
        });
        if (respuesta.redirected || !respuesta.headers.get("Content-Type")?.includes("application/json")) {
            throw new Error("No se pudo procesar la solicitud. Compruebe su sesión e intente nuevamente.");
        }
        const datos = await respuesta.json();
        if (!respuesta.ok || !datos.exito) {
            throw new Error(datos.error || "La operación no pudo completarse.");
        }
        return datos;
    }

    async function cargarDetalle(id, mensaje = "") {
        const numero = Number(id);
        if (!Number.isSafeInteger(numero) || numero <= 0) return;
        const modal = bootstrap.Modal.getOrCreateInstance(detalleModal);
        detalleContenido.innerHTML = '<div class="modal-body" role="status">Cargando el pedido...</div>';
        modal.show();
        try {
            const url = new URL(raiz.dataset.detalleUrl, window.location.origin);
            url.searchParams.set("id", String(numero));
            const respuesta = await fetch(url, {
                credentials: "same-origin",
                headers: { "X-Requested-With": "XMLHttpRequest" }
            });
            if (!respuesta.ok || respuesta.redirected) throw new Error("No se pudo consultar el pedido.");
            detalleContenido.innerHTML = await respuesta.text();
            if (mensaje) aviso(detalleContenido.querySelector("[data-detalle-feedback]"), mensaje, "success");
        } catch (error) {
            // Se usan textContent y código HTML estático, nunca HTML recibido del usuario.
            detalleContenido.innerHTML = '<div class="modal-header"><h2 class="modal-title h5" id="ventasDetalleModalTitulo">Detalle del pedido</h2><button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="Cerrar"></button></div><div class="modal-body"><div class="alert alert-danger" role="alert" data-detalle-fallo></div></div>';
            detalleContenido.querySelector("[data-detalle-fallo]").textContent = error.message;
        }
    }

    raiz.addEventListener("click", evento => {
        const boton = evento.target.closest("[data-venta-id]");
        if (boton) void cargarDetalle(boton.dataset.ventaId);
    });

    function actualizarTotal() {
        if (!formularioNueva) return;
        let subtotal = 0;
        formularioNueva.querySelectorAll(".linea-venta").forEach(fila => {
            const selector = fila.querySelector(".producto-venta");
            const cantidadInput = fila.querySelector(".cantidad-venta");
            const seleccion = selector.selectedOptions[0];
            const elegido = selector.value !== "0";
            cantidadInput.disabled = !elegido;
            if (!elegido) return;
            const precio = Number(seleccion.dataset.precio);
            const unidades = Number(cantidadInput.value);
            const stock = Number(seleccion.dataset.stock);
            if (Number.isFinite(stock) && stock > 0)
                cantidadInput.max = String(Math.min(stock, 10000));
            if (Number.isFinite(precio) && Number.isFinite(unidades) && unidades > 0)
                subtotal += precio * unidades;
        });
        const descuento = Number(formularioNueva.querySelector('[name="Formulario.DescuentoPct"]').value || 0);
        const impuesto = Number(formularioNueva.querySelector('[name="Formulario.ImpuestoPct"]').value || 0);
        const valorDescuento = Math.round((subtotal * descuento / 100 + Number.EPSILON) * 100) / 100;
        const base = subtotal - valorDescuento;
        const valorImpuesto = Math.round((base * impuesto / 100 + Number.EPSILON) * 100) / 100;
        const total = base + valorImpuesto;
        formularioNueva.querySelector("#totalEstimadoPanel").textContent =
            Number.isFinite(total) && total >= 0 ? formatoCRC.format(total) : "Verifique los porcentajes";
    }

    if (formularioNueva) {
        formularioNueva.addEventListener("change", actualizarTotal);
        formularioNueva.addEventListener("input", actualizarTotal);
        actualizarTotal();

        formularioNueva.addEventListener("submit", async evento => {
            evento.preventDefault();
            const error = formularioNueva.querySelector("[data-venta-error]");
            ocultarAviso(error);
            const boton = formularioNueva.querySelector('button[type="submit"]');
            if (!formularioNueva.reportValidity()) return;
            boton.disabled = true;
            try {
                const datos = await enviarFormulario(formularioNueva);
                hayCambios = true;
                nuevaModal.addEventListener("hidden.bs.modal", () => {
                    void cargarDetalle(datos.id, datos.mensaje);
                }, { once: true });
                bootstrap.Modal.getOrCreateInstance(nuevaModal).hide();
            } catch (ex) {
                aviso(error, ex.message);
            } finally {
                boton.disabled = false;
            }
        });
    }

    detalleContenido.addEventListener("submit", async evento => {
        const form = evento.target.closest("form[data-venta-operacion]");
        if (!form) return;
        evento.preventDefault();
        const boton = evento.submitter || form.querySelector('button[type="submit"]');
        if (boton?.dataset.confirmar && !window.confirm(boton.dataset.confirmar)) return;
        const error = detalleContenido.querySelector("[data-detalle-feedback]");
        ocultarAviso(error);
        if (!form.reportValidity()) return;
        if (boton) boton.disabled = true;
        const id = form.querySelector('[name="id"]')?.value;
        try {
            const datos = await enviarFormulario(form);
            hayCambios = true;
            await cargarDetalle(id, datos.mensaje);
        } catch (ex) {
            aviso(error, ex.message);
            if (boton) boton.disabled = false;
        }
    });

    detalleContenido.addEventListener("click", evento => {
        if (evento.target.closest("[data-imprimir-venta]")) {
            document.body.classList.add("venta-imprimir");
            window.print();
        }
    });
    window.addEventListener("afterprint", () => document.body.classList.remove("venta-imprimir"));

    if (catalogoModal) {
        catalogoModal.addEventListener("submit", async evento => {
            const form = evento.target.closest("form[data-producto-form]");
            if (!form) return;
            evento.preventDefault();
            const error = catalogoModal.querySelector("[data-catalogo-error]");
            const exito = catalogoModal.querySelector("[data-catalogo-exito]");
            ocultarAviso(error);
            ocultarAviso(exito);
            if (!form.reportValidity()) return;
            const boton = form.querySelector('button[type="submit"]');
            boton.disabled = true;
            try {
                const datos = await enviarFormulario(form);
                hayCambios = true;
                aviso(exito, datos.mensaje + " Cierre esta ventana para actualizar el catálogo.", "success");
            } catch (ex) {
                aviso(error, ex.message);
                boton.disabled = false;
            } finally {
                boton.disabled = false;
            }
        });
    }

    [nuevaModal, detalleModal, catalogoModal].filter(Boolean).forEach(modal => {
        modal.addEventListener("hidden.bs.modal", () => {
            // Recargar el panel solo al finalizar la operación, sin cambiar de ruta.
            // Al crear una venta, se muestra el detalle antes de recargar.
            if (hayCambios && modal !== nuevaModal) window.location.reload();
        });
    });
})();
