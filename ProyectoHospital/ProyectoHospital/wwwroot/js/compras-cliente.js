// HU33: carrito, historial y pago simulado mediante modales; el servidor valida los datos.
(() => {
  "use strict";
  const raiz=document.querySelector("[data-portal-compras]");
  if(!raiz||!window.bootstrap)return;
  const nuevo=document.getElementById("nuevaCompraModal");
  const detalle=document.getElementById("detalleCompraModal");
  const contenido=document.getElementById("detalleCompraContenido");
  const form=document.getElementById("formCompraCliente");
  const moneda=new Intl.NumberFormat("es-CR",{style:"currency",currency:"CRC",minimumFractionDigits:2});
  let modificado=false;

  function aviso(el,mensaje,tipo="danger"){
    if(!el)return;
    el.textContent=mensaje;
    el.classList.remove("d-none","alert-danger","alert-success");
    el.classList.add("alert-"+tipo);
  }
  async function enviar(f){
    const r=await fetch(f.action,{method:"POST",credentials:"same-origin",
      headers:{"X-Requested-With":"XMLHttpRequest"},body:new FormData(f)});
    if(r.redirected||!r.headers.get("content-type")?.includes("application/json"))
      throw new Error("No se pudo procesar la solicitud. Compruebe su sesión.");
    const datos=await r.json();
    if(!r.ok||!datos.exito)throw new Error(datos.error||"No se pudo completar la operación.");
    return datos;
  }
  function totalizar(){
    let subtotal=0,correcto=true;
    const usados=new Set();
    form.querySelectorAll(".linea-compra").forEach(fila=>{
      const producto=fila.querySelector(".producto-compra");
      const input=fila.querySelector(".cantidad-compra");
      const activo=producto.value!=="0";
      input.disabled=!activo;
      if(!activo)return;
      if(usados.has(producto.value))correcto=false;
      usados.add(producto.value);
      const precio=Number(producto.selectedOptions[0]?.dataset.precio);
      const stock=Number(producto.selectedOptions[0]?.dataset.stock);
      const cantidad=Number(input.value);
      input.max=String(Math.min(stock,10000));
      if(!Number.isFinite(cantidad)||cantidad<1||cantidad>stock||cantidad>10000)correcto=false;
      if(Number.isFinite(precio)&&Number.isFinite(cantidad))subtotal+=precio*cantidad;
    });
    const tasa=Number(raiz.dataset.impuesto||0);
    const impuesto=Math.round((subtotal*tasa/100+Number.EPSILON)*100)/100;
    form.querySelector("[data-subtotal]").textContent=moneda.format(subtotal);
    form.querySelector("[data-impuesto-total]").textContent=moneda.format(impuesto);
    form.querySelector("[data-total]").textContent=moneda.format(subtotal+impuesto);
    form.dataset.valido=String(correcto&&usados.size>0);
  }
  form.addEventListener("input",totalizar);
  form.addEventListener("change",totalizar);
  totalizar();

  async function verPedido(id,mensaje=""){
    const num=Number(id);
    if(!Number.isSafeInteger(num)||num<=0)return;
    contenido.innerHTML='<div class="modal-body" role="status">Cargando pedido...</div>';
    bootstrap.Modal.getOrCreateInstance(detalle).show();
    try{
      const url=new URL(raiz.dataset.detalleUrl,location.origin);
      url.searchParams.set("id",String(num));
      const r=await fetch(url,{credentials:"same-origin",headers:{"X-Requested-With":"XMLHttpRequest"}});
      if(!r.ok||r.redirected)throw new Error(r.status===404?"El pedido no pertenece a esta cuenta.":"No se pudo consultar.");
      contenido.innerHTML=await r.text();
      if(mensaje)aviso(contenido.querySelector("[data-compra-feedback]"),mensaje,"success");
    }catch(error){
      contenido.innerHTML='<div class="modal-header"><h2 class="modal-title h5" id="detalleCompraTitulo">Pedido</h2><button class="btn-close" type="button" data-bs-dismiss="modal" aria-label="Cerrar"></button></div><div class="modal-body"><div class="alert alert-danger" data-error-detalle></div></div>';
      contenido.querySelector("[data-error-detalle]").textContent=error.message;
    }
  }
  raiz.addEventListener("click",e=>{
    const agregar=e.target.closest("[data-agregar-compra]");
    if(agregar){
      const id=agregar.dataset.agregarCompra;
      const filas=[...form.querySelectorAll(".linea-compra")];
      const fila=filas.find(x=>x.querySelector("select").value===id)
        ||filas.find(x=>x.querySelector("select").value==="0");
      if(!fila){window.alert("Máximo seis artículos.");return;}
      const sel=fila.querySelector("select"),qty=fila.querySelector("input");
      if(sel.value===id)qty.value=String(Math.min(Number(qty.value||0)+1,Number(sel.selectedOptions[0]?.dataset.stock||1),10000));
      else{sel.value=id;qty.value="1";}
      totalizar();
      bootstrap.Modal.getOrCreateInstance(nuevo).show();
    }
    const ver=e.target.closest("[data-mi-pedido]");
    if(ver)void verPedido(ver.dataset.miPedido);
  });
  form.addEventListener("submit",async e=>{
    e.preventDefault();
    const error=form.querySelector("[data-compra-error]");
    error.classList.add("d-none");
    totalizar();
    if(!form.reportValidity()||form.dataset.valido!=="true"){
      aviso(error,"Seleccione productos diferentes y cantidades disponibles.");return;
    }
    const boton=form.querySelector('button[type="submit"]');
    boton.disabled=true;
    try{
      const j=await enviar(form);
      modificado=true;
      nuevo.addEventListener("hidden.bs.modal",()=>{void verPedido(j.id,j.mensaje);},{once:true});
      bootstrap.Modal.getOrCreateInstance(nuevo).hide();
    }catch(error){aviso(form.querySelector("[data-compra-error]"),error.message);}
    finally{boton.disabled=false;}
  });
  contenido.addEventListener("submit",async e=>{
    const f=e.target.closest("form[data-operacion-compra]");
    if(!f)return;
    e.preventDefault();
    const boton=e.submitter||f.querySelector('button[type="submit"]');
    if(boton?.dataset.confirmar&&!window.confirm(boton.dataset.confirmar))return;
    if(!f.reportValidity())return;
    const mensaje=contenido.querySelector("[data-compra-feedback]");
    mensaje?.classList.add("d-none");
    boton.disabled=true;
    try{
      const j=await enviar(f);
      modificado=true;
      await verPedido(j.id,j.mensaje);
    }catch(error){aviso(mensaje,error.message);boton.disabled=false;}
  });
  contenido.addEventListener("click",e=>{
    if(e.target.closest("[data-imprimir-compra]")){document.body.classList.add("imprimir-compra");window.print();}
  });
  window.addEventListener("afterprint",()=>document.body.classList.remove("imprimir-compra"));
  detalle.addEventListener("hidden.bs.modal",()=>{if(modificado)location.reload();});
})();
