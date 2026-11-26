namespace HerederosDelReyBackend.DTOs
{
    public class ProveedoresUptadeDto
    {
        
        public string Nombre { get; set; } = null!;

        public string? Contacto { get; set; }

        public string? Nit { get; set; }

        [System.ComponentModel.DataAnnotations.RegularExpression(@"^[67]\d{7}$", ErrorMessage = "El celular debe tener 8 dígitos y empezar con 6 o 7.")]
        public string? Telefono { get; set; }

        public string? Correo { get; set; }

        public string? Direccion { get; set; }

        public string? Observacion { get; set; }
    }
}
