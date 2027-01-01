with RP.Device;
with HAL; use HAL;
with Interfaces;  use Interfaces;
with Picow_Hci_Over_Usb_Config;
package body Util is

   protected body USB_Status is
      procedure Set_Connected (Value : Boolean) is
      begin
         Connected := Value;
      end Set_Connected;

      entry Wait_Connected when Connected is
      begin
         null;
      end Wait_Connected;
   end USB_Status;

   protected body USB_Access is
      procedure Read_BT (Data : System.Address; Len : in out HAL.UInt32) is
      begin
         BT_USB_Serial.Read (Data, Len);
      end Read_BT;

      procedure Write_BT (Data : System.Address; Len : in out HAL.UInt32) is
      begin
         BT_USB_Serial.Write (RP.Device.UDC, Data, Len);
      end Write_BT;

      procedure Read_Serial (Data : out String; Len : out HAL.UInt32) is
      begin
         USB_Serial.Read (Data, Len);
      end Read_Serial;

      procedure Write_Serial (Data : String; Len : out HAL.UInt32) is
      begin
         USB_Serial.Write (RP.Device.UDC, Data, Len);
      end Write_Serial;

      function Is_Connected return Boolean is
      begin
         return BT_USB_Serial.List_Ctrl_State.DTE_Is_Present;
      end Is_Connected;

      function Is_Serial_Connected return Boolean is
      begin
         return USB_Serial.List_Ctrl_State.DTE_Is_Present;
      end Is_Serial_Connected;

      procedure Handler is
      begin
         Util.USB_Stack.Poll;
      end Handler;
   end USB_Access;

   procedure Print (Message : String) is
      First   : Positive := Message'First;
      Written : HAL.UInt32;
      Max_Try : Natural := 3;
   begin
      while First <= Message'Last
        and then USB_Access.Is_Serial_Connected
      loop
         USB_Access.Write_Serial
           (Message (First .. Natural'Min (Message'Last, First + 63)),
            Written);
         First := First + Natural (Written);

         if Written = 0 then
            Max_Try := Max_Try - 1;
         end if;
         if Max_Try = 0 then
            Log_Failed := Log_Failed + 1;
            return;
         end if;
      end loop;

   end Print;

   procedure Init_USB_Stack
   is
      use all type USB.Device.Init_Result;
      use Picow_Hci_Over_Usb_Config;
      Fatal_Error     : exception;
      Max_Packet_Size : constant := 64;

      Status : USB.Device.Init_Result;
   begin
      if Enable_Logs then
         if not USB_Stack.Register_Class (USB_Serial'Unchecked_Access) then
            raise Fatal_Error with "Failed to register USB Serial device class";
         end if;
      end if;
      if not USB_Stack.Register_Class (Bluetooth_Class'Unchecked_Access) then
         raise Fatal_Error with "Failed to register USB Serial device class";
      end if;

      -- if not USB_Stack.Register_Class (BT_USB_Serial'Unchecked_Access) then
      --    raise Fatal_Error with "Failed to register USB Serial device class";
      -- end if;


      Status :=
         USB_Stack.Initialize
            (Controller      => RP.Device.UDC'Access,
            Manufacturer    => USB.To_USB_String ("Raspberry Pi"),
            Product         => USB.To_USB_String ("Ada HCI over USB"),
            Serial_Number   => USB.To_USB_String ("42"),
            Max_Packet_Size => Max_Packet_Size);

      if Status /= USB.Device.Ok then
         raise Fatal_Error with "Stack initialization failed:" & Status'Image;
      end if;

      USB_Stack.Start;
   end Init_USB_Stack;

end Util;