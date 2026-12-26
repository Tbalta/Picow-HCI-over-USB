with USB.Device.Serial;
with USB.Device;
with USB;

package Util is
   pragma Elaborate_Body;


   protected USB_Status is
      procedure Set_Connected (Value : Boolean);
      entry Wait_Connected;
   private
      Connected : Boolean := False;
   end USB_Status;

   procedure Print (Message : String);

   USB_Serial :
     aliased USB.Device.Serial.Default_Serial_Class
               (TX_Buffer_Size => 64, RX_Buffer_Size => 64);
   USB_Stack  : USB.Device.USB_Device_Stack (Max_Classes => 2);
end Util;
