#!/usr/bin/env python3
"""Iconos de color de las cosas que se encuentran en la torre (systems/ui/iconos/it_*.svg). Dibujos propios, planos con dos o tres tonos.
Uso: python3 tools/ui/iconos_botin.py"""
import os
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../systems/ui/iconos")
I = {
"lingote": '<path d="M14 62 28 34h40l14 28z" fill="#f2b93b"/><path d="M28 34h40l4 8H24z" fill="#ffe08a"/><path d="M14 62h68v8H14z" fill="#b57c17"/><path d="M36 50h24" stroke="#a56f12" stroke-width="4"/>',
"monedas_oro": '<ellipse cx="38" cy="66" rx="24" ry="9" fill="#a56f12"/><path d="M14 54v12h48V54z" fill="#c98d1f"/><ellipse cx="38" cy="54" rx="24" ry="9" fill="#f2b93b"/><ellipse cx="38" cy="54" rx="15" ry="5" fill="#ffe08a"/><circle cx="68" cy="38" r="17" fill="#f2b93b"/><circle cx="68" cy="38" r="11" fill="#ffe08a"/><path d="M68 31v14" stroke="#b57c17" stroke-width="4"/>',
"joyas": '<path d="M16 44h64v32H16z" fill="#5a1f33"/><path d="M16 44 24 28h48l8 16z" fill="#7d2c48"/><path d="M34 52h28l8 8-22 18-22-18z" fill="#9fe6ff"/><path d="M34 52l6 8 8-8 8 8 6-8M26 60h44M40 60l8 18 8-18" stroke="#3aa0c9" stroke-width="2" fill="none"/>',
"reloj": '<path d="M38 12h20l3 20H35zM35 64h26l-3 20H38z" fill="#3d4248"/><circle cx="48" cy="48" r="21" fill="#e0b04a"/><circle cx="48" cy="48" r="16" fill="#14202b"/><path d="M48 37v11l8 5" stroke="#f4f4f4" stroke-width="3" fill="none"/><rect x="69" y="45" width="5" height="6" fill="#b58a2c"/>',
"cuadro": '<path d="M20 66 62 20l14 12-42 46z" fill="#e9dcc0"/><path d="M62 20c4-5 18 6 14 12s-18-6-14-12z" fill="#c7b48b"/><path d="M36 48l15 13" stroke="#a8352f" stroke-width="6"/><path d="M20 66c-4 5 9 17 14 12" fill="#c7b48b"/>',
"documentos": '<path d="M24 14h36l14 14v54H24z" fill="#efe9db"/><path d="M60 14v14h14z" fill="#c9bfa7"/><path d="M32 38h34M32 47h34M32 56h22" stroke="#6d6a62" stroke-width="3"/><path d="M36 74l30-12" stroke="#b9372f" stroke-width="7"/>',
"placa": '<path d="M12 34h70v32H12z" fill="#22282e"/><path d="M12 66h50v6H12z" fill="#d9a63a"/><circle cx="34" cy="50" r="12" fill="#3b444d"/><circle cx="62" cy="50" r="12" fill="#3b444d"/><path d="M34 40v20M24 50h20M62 40v20M52 50h20" stroke="#8fa0ae" stroke-width="3"/><path d="M82 28v44" stroke="#9aa5ad" stroke-width="4"/>',
"ram": '<path d="M10 36h76v22H10z" fill="#1f6b3f"/><path d="M16 41h12v12H16zM33 41h12v12H33zM50 41h12v12H50zM67 41h12v12H67z" fill="#15181b"/><path d="M12 58h72v7H12z" fill="#d9a63a"/>',
"telefono": '<rect x="30" y="10" width="36" height="76" rx="7" fill="#1b2127"/><rect x="34" y="18" width="28" height="56" fill="#3b86c9"/><path d="M34 74 62 30v44z" fill="#62abe6"/><circle cx="48" cy="80" r="2.6" fill="#7e8a94"/>',
"notebook": '<path d="M22 22h52v38H22z" fill="#2a3138"/><path d="M26 26h44v30H26z" fill="#4e93cf"/><path d="M26 56 60 26h10v30z" fill="#74b2e6"/><path d="M12 62h72l-6 10H18z" fill="#79848d"/>',
"whisky": '<path d="M40 10h16v16l6 8v50H34V34l6-8z" fill="#8a4a14"/><path d="M40 10h16v8H40z" fill="#22160b"/><path d="M34 46h28v24H34z" fill="#efe2c2"/><path d="M39 54h18M42 61h12" stroke="#6a4a22" stroke-width="3"/>',
"comida": '<path d="M24 26h48v46H24z" fill="#b5392e"/><ellipse cx="48" cy="26" rx="24" ry="8" fill="#cfd6db"/><ellipse cx="48" cy="26" rx="17" ry="5" fill="#9aa5ad"/><path d="M24 72c0 11 48 11 48 0" fill="#8d2a22"/><path d="M24 42h48v16H24z" fill="#efe2c2"/>',
"herramienta": '<path d="M62 14a18 18 0 0 0-17 24L16 67l13 13 29-29a18 18 0 0 0 24-19L70 43 56 40l-3-14z" fill="#aeb8c0"/><path d="M16 67l13 13 9-9-13-13z" fill="#c23b2e"/>',
"cobre": '<ellipse cx="48" cy="50" rx="34" ry="24" fill="#8a4a1e"/><ellipse cx="48" cy="45" rx="34" ry="24" fill="#d07a38"/><ellipse cx="48" cy="45" rx="25" ry="17" fill="none" stroke="#f0a564" stroke-width="4"/><ellipse cx="48" cy="45" rx="13" ry="8" fill="#3a2314"/>',
"cigarros": '<path d="M26 34h44v46H26z" fill="#e8e4da"/><path d="M26 34h44v18H26z" fill="#b5392e"/><path d="M34 16h8v18h-8zM46 12h8v22h-8zM58 18h8v16h-8z" fill="#f4efe2"/><path d="M34 16h8v6h-8zM46 12h8v6h-8zM58 18h8v6h-8z" fill="#c98d4a"/>',
"prototipo": '<path d="M18 30h60v42H18z" fill="#1a2026"/><path d="M18 30h60v8H18z" fill="#39434c"/><circle cx="48" cy="55" r="13" fill="#0e3b4f"/><circle cx="48" cy="55" r="8" fill="#39d6ff"/><path d="M36 22h24v8H36z" fill="#39434c"/><path d="M24 66h8M64 66h8" stroke="#f2b93b" stroke-width="4"/>',
"tarjeta": '<g transform="rotate(-14 48 48)"><rect x="14" y="28" width="68" height="42" rx="5" fill="#2f6fae"/><path d="M14 37h68v8H14z" fill="#12283d"/><path d="M22 58h26" stroke="#bcd9f2" stroke-width="4"/><rect x="62" y="52" width="13" height="11" rx="2" fill="#f2b93b"/></g>',
"tarjeta_roja": '<g transform="rotate(-14 48 48)"><rect x="14" y="28" width="68" height="42" rx="5" fill="#b3271f"/><path d="M14 37h68v8H14z" fill="#3a0d0a"/><path d="M22 58h26" stroke="#ffd2c9" stroke-width="4"/><rect x="62" y="52" width="13" height="11" rx="2" fill="#f2b93b"/></g>',
"billetes": '<path d="M12 38h66v32H12z" fill="#2f6b45"/><path d="M16 32h66v32H16z" fill="#4c9a66"/><circle cx="49" cy="48" r="9" fill="#cfe9d6"/><path d="M42 32h14v32H42z" fill="#efe2c2" opacity=".55"/>',
"municion": '<path d="M22 78V40l7-18 7 18v38zM41 78V40l7-18 7 18v38zM60 78V40l7-18 7 18v38z" fill="#d9a63a"/><path d="M22 40l7-18 7 18zM41 40l7-18 7 18zM60 40l7-18 7 18z" fill="#c0713a"/><path d="M22 70h14v8H22zM41 70h14v8H41zM60 70h14v8H60z" fill="#a87a1f"/>',
"granada": '<ellipse cx="46" cy="56" rx="22" ry="26" fill="#4a5a38"/><path d="M36 18h18v12H36z" fill="#7e8a94"/><path d="M54 20c14 0 18 10 18 28" stroke="#aeb8c0" stroke-width="5" fill="none"/><path d="M26 48h40M25 60h42M39 33v46M53 33v46" stroke="#33402a" stroke-width="3"/>',
"venda": '<rect x="18" y="32" width="60" height="34" rx="16" fill="#efe9db"/><rect x="34" y="32" width="28" height="34" fill="#d9cfb8"/><path d="M48 40v18M39 49h18" stroke="#c23b2e" stroke-width="6"/>',
"botiquin": '<rect x="14" y="30" width="68" height="46" rx="6" fill="#b3271f"/><path d="M36 30v-8h24v8" stroke="#8d1d17" stroke-width="6" fill="none"/><circle cx="48" cy="53" r="15" fill="#f4efe6"/><path d="M48 44v18M39 53h18" stroke="#b3271f" stroke-width="6"/>',
"inyeccion": '<g transform="rotate(45 48 48)"><rect x="38" y="24" width="20" height="38" fill="#cfe6f2"/><rect x="38" y="42" width="20" height="20" fill="#3fc48a"/><path d="M48 62v20" stroke="#aeb8c0" stroke-width="3"/><path d="M48 8v16M38 8h20" stroke="#7e8a94" stroke-width="5"/></g>',
}
for n, c in I.items():
    open(os.path.join(D, "it_%s.svg" % n), "w").write('<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 96 96">%s</svg>\n' % c)
print(len(I), "iconos")
